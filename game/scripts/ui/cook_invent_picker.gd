class_name CookInventPicker
extends Control
## Janelinha de ingredientes da aba Inventar (cozinha v2): abre ao tocar num espaço da panela e cobre a área entre a fileira de
## tipos e o rodapé. Uma tábua com cabeçalho (etiqueta da categoria do espaço, "Escolha o ingrediente" e X), seção "Combina com o
## espaço" (recomendados fixos; os que acabaram ficam cinza com "Acabou" e não se escolhem) e "Outros ingredientes" (os que
## combinam e que o jogador tem), em 4 colunas que rolam; embaixo "Selecionar" (verde) e "Remover" (amarelo). O X, o toque fora e
## Esc fecham sem mudar nada. A geometria sai do `CookV2.Geo` do painel.
##
## Nós: `InvPicker` (esta), `InvPickerScroll`, `InvCell_<item>` (metas `selected`, `recommended`, `out`, `in_pot`; filhos `Name`,
## `Qty` ou `OutPill`), `InvSelect`, `InvRemove`, `InvPickerClose`, `InvPickerBar` (só quando a lista passa da altura),
## `InvPickerCatcher`.

const INK := CookV2.INK
const COLS := 4
const GAP := 4.0
const CELL_H := 70.0
const PANEL_IN := 12.0  # folga interna da tábua (a célula precisa caber "Batata-doce" em 11 px)
const HEAD_H := 22.0
const LANE := 14.0  # a mesma faixa da barra de rolagem da lista de pratos
const PAD_TOP := 10.0  # folga em cima do conteúdo: a etiqueta "Na panela" e o brilho da célula escolhida não cortam
const PAD_SIDE := 4.0

var owner_view: CookInvent
var slot_index := 0
var kind := ""
var selected := ""

var _catcher: Control
var _scroll: CookScroll
var _bar: Control
var _thumb: Control
var _thumb_hit: Control
var _fade: TextureRect
var _lane := Rect2()
var _lane_x := 0.0
var _track_top := 0.0
var _track_bottom := 0.0
var _select: Control
var _closing := false
var _thumb_drag := false


func _init(view: CookInvent, index: int) -> void:
	owner_view = view
	slot_index = index
	kind = CookInvent.slot_kind(index)
	selected = str(CookInvent.slot_items()[index])
	name = "InvPicker"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var g := owner_view.geo
	# Toque fora: fecha só a janelinha (o toque é engolido).
	_catcher = Control.new()
	_catcher.name = "InvPickerCatcher"
	_catcher.position = Vector2(-3000, -3000)
	_catcher.size = Vector2(7000, 7000)
	_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_catcher.gui_input.connect(_on_catcher_input)
	add_child(_catcher)
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color8(60, 30, 10, 90)
	dim.position = Vector2(0, CookV2.dim_top(g))
	dim.size = Vector2(g.w, g.cream_bot + 3.0 - CookV2.dim_top(g))
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var plank := Rect2(g.ix0 - 3.0, g.types_bot, g.iw + 6.0, g.cream_bot - 4.0 - g.types_bot)
	var backing := Control.new()  # o toque dentro da janela nunca chega ao catcher
	backing.name = "Backing"
	backing.position = plank.position
	backing.size = plank.size
	backing.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backing)
	CookV2.box(self, "plank", plank, 48, 0.40, "Panel")
	var x0 := plank.position.x + PANEL_IN
	var x1 := plank.position.x + plank.size.x - PANEL_IN
	var top := plank.position.y + PANEL_IN
	var bottom := plank.end.y - PANEL_IN
	# Cabeçalho: etiqueta da categoria + título + X.
	var kind_name := str(Database.invent.get("slot_kinds", {}).get(kind, {}).get("name", kind))
	var tag_piece := "tag_" + kind if kind != "free" and CookV2.CORE.has("tag_" + kind) else "tag_free"
	CookV2.box(self, tag_piece, Rect2(x0, top + 6.0, 62.0, 18.0), 38, 18.0 / 78.0, "Tag")
	CookV2.at(self, kind_name, x0 + 31.0, top + 15.0, 11, CookV2.WHITE if kind in CookInvent.DARK_TAGS else INK, "c", 11, 58.0, Color(0, 0, 0, 0), 0, "TagText")
	CookV2.txt(self, "Escolha o ingrediente", Rect2(x0 + 70.0, top, x1 - x0 - 70.0 - 36.0, 30.0), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, 11, 1, Color(0, 0, 0, 0), 0, "Title")
	var close_rect := Rect2(x1 - 28.0, top + 1.0, 28.0, 28.0)
	var close_node := CookV2.button(self, "InvPickerClose", close_rect, close)
	CookV2.contained(close_node, "close", close_rect.size / 2.0, 28.0, "Art")
	# Botões.
	var button_y := bottom - g.btn_h
	var pair := CookV2.two_buttons(self, g.px0, g.px1, button_y,  # os mesmos lados dos botões da tábua
		{"name": "InvSelect", "text": "Selecionar", "icon": "hat", "action": _confirm},
		{"name": "InvRemove", "text": "Remover", "icon": "heart", "action": _clear_slot}, g.btn_h)
	_select = pair[0]
	# Lista que rola (acaba ACIMA dos botões) e a barra: mesma faixa de 14 px da lista de pratos.
	var list_top := top + 34.0
	var list_bottom := button_y - 6.0
	var grid_w := (x1 - x0) - LANE - 5.0
	_lane = Rect2(x0 - PAD_SIDE, list_top, grid_w + 2.0 * PAD_SIDE, list_bottom - list_top)
	_lane_x = x1 - LANE / 2.0
	_scroll = CookScroll.new()
	_scroll.name = "InvPickerScroll"
	_scroll.position = _lane.position
	_scroll.size = _lane.size
	_scroll.scrolled.connect(_sync_bar)
	add_child(_scroll)
	_build_fade()
	_build_bar()
	refresh()


## Esmaece a beirada de baixo (12 px) enquanto ainda há lista para ver.
func _build_fade() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(CookV2.CREAM_BG, 0.0))
	gradient.set_color(1, CookV2.CREAM_BG)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	texture.width = 8
	texture.height = 12
	_fade = TextureRect.new()
	_fade.name = "ListFade"
	_fade.texture = texture
	_fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fade.stretch_mode = TextureRect.STRETCH_SCALE
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.position = Vector2(_lane.position.x, _lane.end.y - 12.0)
	_fade.size = Vector2(_lane.size.x, 12.0)
	add_child(_fade)


func _on_catcher_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
		close()
	_catcher.accept_event()


func close() -> void:
	if _closing:
		return
	_closing = true
	if owner_view != null and owner_view.picker == self:
		owner_view.picker = null
	queue_free()


# --- Conteúdo ---------------------------------------------------------------------------

## Ingredientes recomendados do espaço (fixos, na ordem do JSON) e os outros que combinam e que o jogador tem.
func _lists() -> Dictionary:
	var rec: Array = CookInvent.recommended(slot_index)
	var others: Array = []
	for item: String in Database.invent.get("items", {}):
		if item in rec or not CookInvent.fits(item, kind) or not CookInvent.ingredient_open(item):
			continue
		if CookInvent.remaining(item, slot_index) > 0 or item == str(CookInvent.slot_items()[slot_index]):
			others.append(item)
	return {"rec": rec, "others": others}


func refresh() -> void:
	if _scroll == null:
		return
	var offset := _scroll.offset
	for child in _scroll.content.get_children():
		_scroll.content.remove_child(child)
		child.queue_free()
	var lists := _lists()
	var rec: Array = lists.rec
	var others: Array = lists.others
	var width := _lane.size.x - 2.0 * PAD_SIDE
	var y := PAD_TOP
	var limit_text := ""
	for item: String in rec + others:
		limit_text = CookInvent.limit_note(item, slot_index)
		if limit_text != "":
			break
	if limit_text != "":
		var note := CookV2.txt(_scroll.content, limit_text, Rect2(PAD_SIDE, y - 4.0, width, 16.0), 12, CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT, 12, 1, Color(0, 0, 0, 0), 0, "InvLimitNote")
		note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		y += 16.0
	if not rec.is_empty():
		y = _heading("Combina com o espaço", "HeadMatch", y, width)
		y = _grid(rec, y, true, width)
	if not others.is_empty():
		y = _heading("Outros ingredientes", "HeadOther", y + 4.0, width)
		y = _grid(others, y, false, width)
	_scroll.content.size = Vector2(_lane.size.x, y + 4.0)
	_scroll.move_to(offset)
	_sync_bar()


## Título de seção: texto pequeno e fio fino por baixo.
func _heading(text: String, node_name: String, top: float, width: float) -> float:
	var box := CookInvent._node(node_name, Vector2(PAD_SIDE, top), Vector2(width, HEAD_H))
	_scroll.content.add_child(box)
	CookV2.at(box, text, 2.0, 9.0, 12, INK, "l", 11, width - 4.0)
	var line := ColorRect.new()
	line.color = CookV2.LINE
	line.position = Vector2(0, HEAD_H - 2.0)
	line.size = Vector2(width, 1.0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)
	return top + HEAD_H + 4.0


## Grade de células (4 por linha); devolve o y do fim da última linha.
func _grid(list: Array, top: float, is_recommended: bool, width: float) -> float:
	var cell_w := (width - GAP * (COLS - 1)) / COLS
	var bottom := top
	for i in list.size():
		var cell := _cell(str(list[i]), is_recommended, cell_w)
		cell.position = Vector2(PAD_SIDE + (i % COLS) * (cell_w + GAP), top + float(i / COLS) * (CELL_H + GAP))
		_scroll.content.add_child(cell)
		bottom = cell.position.y + CELL_H
	return bottom + GAP


## Célula de ingrediente (igual em todas): fundo, figura (centro em y 20), nome (y 40, encolhe até caber) e selo de 13 px embaixo.
func _cell(item: String, is_recommended: bool, cell_w: float) -> Control:
	var left := CookInvent.remaining(item, slot_index)
	var limit := CookInvent.limit_note(item, slot_index)
	var out := left <= 0 or limit != ""
	var on := item == selected and not out
	var in_pot := item == str(CookInvent.slot_items()[slot_index])
	var cell := CookInvent._node("InvCell_" + item, Vector2.ZERO, Vector2(cell_w, CELL_H))
	var piece := "card_out" if out else ("card_on" if on else "card")
	CookV2.box(cell, "card_out" if out else ("card_on" if on else "card"), Rect2(0, 0, cell_w, CELL_H), 40, 0.25, "Art")
	CookV2.item(cell, item, Vector2(cell_w / 2.0, 20.0), 28.0, "Figure")
	var name_w := cell_w - 2.0
	CookV2.txt(cell, Database.item_name(item), Rect2(1.0, 35.0, name_w, 15.0), 11, INK if not out else CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, Color(0, 0, 0, 0), 0, "Name")
	var pill_w := cell_w - 16.0
	var pill_y := CELL_H - 14.0 - 4.0
	if out:
		CookV2.box(cell, "pill_missing", Rect2(8.0, pill_y, pill_w, 14.0), 34, 14.0 / 75.0, "OutPill")
		CookV2.txt(cell, "Só 1" if limit != "" and left > 0 else "Acabou", Rect2(6.0, pill_y, cell_w - 12.0, 14.0), 11, CookV2.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, Color(0, 0, 0, 0), 0, "OutText")
	else:
		CookV2.box(cell, "pill_neutral", Rect2(8.0, pill_y, pill_w, 14.0), 38, 14.0 / 78.0, "QtyPill")
		CookV2.txt(cell, "×%d" % left, Rect2(8.0, pill_y, pill_w, 14.0), 11, INK, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, Color(0, 0, 0, 0), 0, "Qty")
	if in_pot:
		var tag_w := minf(62.0, cell_w - 2.0)
		CookV2.box(cell, "pill_gold", Rect2(1.0, -8.0, tag_w, 15.0), 38, 15.0 / 77.0, "PotTag")
		CookV2.txt(cell, "Na panela", Rect2(1.0, -8.0, tag_w, 15.0), 11, INK, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, Color(0, 0, 0, 0), 0, "PotText")
	cell.set_meta("item", item)
	cell.set_meta("selected", on)
	cell.set_meta("recommended", is_recommended)
	cell.set_meta("out", out)
	cell.set_meta("in_pot", in_pot)
	cell.set_meta("limit", limit)
	if not out:
		cell.set_meta("on_tap", _pick.bind(item))
	elif limit != "":
		cell.set_meta("on_tap", func() -> void: Events.toast_requested.emit(limit))
	return cell


func _pick(item: String) -> void:
	selected = item
	refresh()


# --- Botões -----------------------------------------------------------------------------

func _confirm() -> String:
	if selected == "":
		Events.toast_requested.emit("Toque em um ingrediente")
		Motion.shake(_select)
		return "Toque em um ingrediente"
	var view := owner_view
	var index := slot_index
	var item := selected
	close()
	view.set_slot(index, item)
	return ""


func _clear_slot() -> void:
	var view := owner_view
	var index := slot_index
	close()
	view.set_slot(index, "")


# --- Barra de rolagem (as mesmas peças da lista de pratos: faixa de 14 px, trilho 10, pegador 7, setas) ---------------

func _build_bar() -> void:
	_track_top = _lane.position.y + 13.0
	_track_bottom = _lane.end.y - 13.0
	_bar = CookInvent._node("InvPickerBar", Vector2.ZERO, size)
	add_child(_bar)
	var up := CookInvent._node("Up", Vector2(_lane_x - 6.0, _lane.position.y - 1.0), Vector2(12, 12))
	_bar.add_child(up)
	CookV2.contained(up, "scroll_up", Vector2(6, 6), 12.0, "Art")
	CookPanel.widen(up, Vector4(6, 16, 6, 16), func() -> void: _scroll.scroll_to(_scroll.offset - (CELL_H + GAP))).set_meta("lane_hit", true)
	var down := CookInvent._node("Down", Vector2(_lane_x - 6.0, _lane.end.y - 11.0), Vector2(12, 12))
	_bar.add_child(down)
	CookV2.contained(down, "scroll_down", Vector2(6, 6), 12.0, "Art")
	CookPanel.widen(down, Vector4(6, 16, 6, 16), func() -> void: _scroll.scroll_to(_scroll.offset + (CELL_H + GAP))).set_meta("lane_hit", true)
	CookV2.box(_bar, "scroll_track", Rect2(_lane_x - 5.0, _track_top, 10.0, _track_bottom - _track_top), 30, 10.0 / 59.0, "Track")
	_thumb = CookV2.box(_bar, "scroll_thumb", Rect2(_lane_x - 3.5, _track_top + 2.0, 7.0, 30.0), 26, 7.0 / 51.0, "Thumb")
	_thumb_hit = CookInvent._node("ThumbHit", Vector2(_lane_x - 3.5, _track_top + 2.0), Vector2(7, 30))
	_bar.add_child(_thumb_hit)
	CookPanel.widen(_thumb_hit, Vector4(8, 0, 8, 0), Callable(), _on_thumb_input).set_meta("lane_hit", true)


func _sync_bar() -> void:
	if _thumb == null or _scroll == null:
		return
	var travel := _track_bottom - _track_top - 4.0
	var content := maxf(_scroll.content_length(), 1.0)
	var view := _scroll.view_length()
	var height := travel if content <= view else clampf(travel * view / content, 30.0, travel)
	var share := 0.0 if _scroll.max_offset() <= 0.0 else _scroll.offset / _scroll.max_offset()
	var top := _track_top + 2.0 + (travel - height) * share
	CookV2.place(_thumb, Rect2(_lane_x - 3.5, top, 7.0, height))
	_thumb_hit.position = Vector2(_lane_x - 3.5, top)
	_thumb_hit.size = Vector2(7.0, height)
	var scrolls := _scroll.max_offset() > 0.0
	_thumb.visible = scrolls
	_thumb_hit.visible = scrolls
	_fade.visible = _scroll.max_offset() - _scroll.offset > 1.0


func _on_thumb_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_thumb_drag = button.pressed
		_thumb_hit.accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _thumb_drag:
		var travel := _track_bottom - _track_top - 4.0 - _thumb_hit.size.y
		if travel > 0.0:
			_scroll.scroll_to(_scroll.offset + motion.relative.y * _scroll.max_offset() / travel, false)
		_thumb_hit.accept_event()
