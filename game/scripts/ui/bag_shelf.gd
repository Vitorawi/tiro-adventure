class_name BagShelf
extends Control
## Uma página da Mochila: o lugar aberto por dentro (geladeira, silo, armazém, baú ou a mochila de couro) com três
## prateleiras de três coisas. Só desenha; quem rola e quem toca é a `BagPage`. As contas são as do protótipo aprovado,
## numa coluna de 360 de largura.

const FIRST_X := 30.0
const STEP := 98.0
const SHELF_X := 14.0
const SHELF_W := 332.0
const OPEN_X := 24.0     # onde começa o vão do desenho
const ASIDE := 46.0      # quanto as outras prateleiras saem quando uma coisa vem para a frente

var depot := ""
var part := 0
var parts := 1
var ids: Array[String] = []
var skin: Dictionary = {}
var rows: Array[Control] = []
var cells: Array[BagCell] = []
var _top := 160.0
var _row_h := 138.0
var _filled := false
var _art := TextureRect.new()
var _void: Label
var _key := ""
var _boards: Array[TextureRect] = []
var _kept: Array[Texture2D] = []   # desenhos trazidos antes da hora


## `top` e `bottom`: o vão entre a faixa e os cartões.
static func make(place: String, items: Array[String], index: int, count: int, top: float, bottom: float) -> BagShelf:
	var shelf := BagShelf.new()
	shelf.name = "Shelf_%s_%d" % [place, index]
	shelf.depot = place
	shelf.part = index
	shelf.parts = count
	shelf.ids = items
	shelf.skin = BagModel.skin(place)
	shelf._build(top, bottom)
	return shelf


func _build(top: float, bottom: float) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_top = top
	_row_h = (bottom - top) / 3.0
	var key := depot if BagModel.SKIN.has(depot) else BagModel.SPECIAL
	var data: Dictionary = BagModel.art().depots[key]
	var gap: Array = data.open
	var tall := (bottom - top) / (float(gap[3]) - float(gap[1]))
	MissionBalloon._picture(_art, self, "Depot")
	_key = key
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	_art.position = Vector2(OPEN_X - float(gap[0]), top - float(gap[1]) * tall)
	_art.size = Vector2(float(data.size[0]), float(data.size[1]) * tall)
	for i in 3:
		var row := Control.new()
		row.name = "Row_%d" % i
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.position.y = rest_y(i)
		add_child(row)
		rows.append(row)
		if i < 2:
			var under := MissionBalloon._picture(TextureRect.new(), row, "Under")
			under.texture = _under()
			under.stretch_mode = TextureRect.STRETCH_SCALE
			under.position = Vector2(OPEN_X, float(skin.h) - 3.0)
			under.size = Vector2(312.0, 16.0)
		var board := MissionBalloon._picture(TextureRect.new(), row, "Board")
		_boards.append(board)
		board.stretch_mode = TextureRect.STRETCH_SCALE
		board.position = Vector2(SHELF_X, 0.0)
		board.size = Vector2(SHELF_W, float(skin.h))
	if ids.is_empty():
		_void = HomeUi.text(self, "Vazio por enquanto", Rect2(OPEN_X, top + _row_h + 44.0, 312.0, 30.0), 18, Palette.WOOD_CREAM,
			Color("5a270a"), 4, "BagEmpty")


static var _under_art: GradientTexture2D


## A sombra que a prateleira faz embaixo dela.
static func _under() -> GradientTexture2D:
	if _under_art == null:
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.24, 0.1, 0.02, 0.34))
		ramp.set_color(1, Color(0.24, 0.1, 0.02, 0.0))
		_under_art = GradientTexture2D.new()
		_under_art.gradient = ramp
		_under_art.fill_to = Vector2(0.0, 1.0)
		_under_art.width = 4
		_under_art.height = 16
	return _under_art


func rest_y(row: int) -> float:
	return _top + (row + 1) * _row_h + (7.0 if row == 2 else 1.0) - float(skin.h)


## As coisas entram só quando a página está perto (as de longe não carregam desenho nenhum).
func fill() -> void:
	if _filled:
		return
	_filled = true
	_art.texture = load(BagModel.DIR + "depot_%s.png" % _key)
	for board: TextureRect in _boards:
		board.texture = load(BagModel.DIR + "shelf_%s.png" % _key)
	var art_h := clampf(_row_h - 52.0, 64.0, 90.0)
	var above := minf(86.0, _row_h - float(skin.h) + float(skin.foot) + 2.0)
	for i in ids.size():
		var cell := BagCell.make(ids[i], skin, art_h, above)
		cell.position = Vector2(FIRST_X + (i % 3) * STEP, float(skin.foot) - art_h)
		rows[i / 3].add_child(cell)
		cells.append(cell)
	_kept.clear()


## Traz UM desenho desta página antes de ela ser vista. Falso = não falta nenhum. Num celular cada um custa uns milésimos: um
## por vez não se nota, todos juntos travam a rolagem.
func warm() -> bool:
	if _filled:
		return false
	var step := _kept.size()
	if step >= ids.size() + 2:
		fill()
		return true
	_kept.append(load(BagModel.DIR + "%s_%s.png" % ["depot" if step == 0 else "shelf", _key]) as Texture2D if step < 2 else BagModel.picture(ids[step - 2]))
	return true


func filled() -> bool:
	return _filled


func cell_of(id: String) -> BagCell:
	for cell: BagCell in cells:
		if cell.id == id:
			return cell
	return null


func row_of(id: String) -> int:
	return maxi(0, ids.find(id)) / 3


## A coisa debaixo de um ponto desta página (a casa inteira conta, com o nome).
func cell_at(at: Vector2) -> BagCell:
	for cell: BagCell in cells:
		var row := cell.get_parent() as Control
		if Rect2(row.position + cell.position, cell.size).has_point(at):
			return cell
	return null


# --- Movimento ---------------------------------------------------------------------------------------------------

## As prateleiras sobem e as coisas caem nelas.
func enter(anim: HomeAnim) -> void:
	for i in rows.size():
		var row := rows[i]
		var y := rest_y(i)
		anim.run(row, 240.0, func(p: float) -> void:
			row.position.y = y + 16.0 * (1.0 - p)
			row.modulate.a = p, HomeAnim.EASE_OUT, i * 45.0)
	for i in cells.size():
		cells[i].fall(anim, 90.0 + (i / 3) * 70.0 + (i % 3) * 42.0)


## Uma coisa vem para a frente: a prateleira dela desce (ou sobe) até `floor_y` e as outras saem de cena.
func focus(row: int, floor_y: float, anim: HomeAnim, ms: float = 430.0) -> void:
	for i in rows.size():
		var node := rows[i]
		anim.stop(node)
		var mine := i == row
		var y := floor_y - float(skin.foot) if mine else rest_y(i) + (-ASIDE if i < row else ASIDE)
		if ms <= 0.0:
			anim.stop([node.get_instance_id(), ^"position:y"])
			anim.stop([node.get_instance_id(), ^"modulate:a"])
			node.position.y = y
			node.modulate.a = 1.0 if mine else 0.0
		else:
			anim.to(node, ^"position:y", y, ms, [0.35, 0.05, 0.25, 1.0])
			anim.to(node, ^"modulate:a", 1.0 if mine else 0.0, 200.0)
	for cell: BagCell in cells:
		if ms <= 0.0:
			cell.modulate.a = 0.0
		else:
			anim.to(cell, ^"modulate:a", 0.0, 140.0)


## Tudo volta para o lugar.
func unfocus(anim: HomeAnim, ms: float = 380.0) -> void:
	for i in rows.size():
		if ms <= 0.0:
			anim.stop([rows[i].get_instance_id(), ^"position:y"])
			anim.stop([rows[i].get_instance_id(), ^"modulate:a"])
			rows[i].position.y = rest_y(i)
			rows[i].modulate.a = 1.0
		else:
			anim.to(rows[i], ^"position:y", rest_y(i), ms, [0.35, 0.05, 0.25, 1.0])
			anim.to(rows[i], ^"modulate:a", 1.0, 200.0)
	for cell: BagCell in cells:
		cell.set_away(false)
		if ms <= 0.0:
			anim.stop([cell.get_instance_id(), ^"modulate:a"])
			cell.modulate.a = 1.0
		else:
			anim.to(cell, ^"modulate:a", 1.0, 200.0)


## O balanço da rolagem.
func tilt(degrees: float) -> void:
	for cell: BagCell in cells:
		cell.swing.rotation = deg_to_rad(degrees * cell.lean)
