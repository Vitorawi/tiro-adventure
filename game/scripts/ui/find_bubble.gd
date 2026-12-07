class_name FindBubble
extends Control
## Achado do faro em balão de madeira junto do montinho, sem tela cheia (pedido do Vitor, 01/12/2026: o cartão grande
## "Novo achado!" a cada achado virava ~15 telas ao longo do jogo). Um balão só por cavada junta tudo o que veio:
## o achado novo (ou a novidade, ex. mudas de morango), o progresso do álbum ou do mapa e o pedaço de receita.
## Não bloqueia nada: some sozinho em alguns segundos; tocar leva à Coleção → Achados. Fica abaixo das folhas e do
## HUD. O mapa completo e o tesouro continuam com a festa grande (`Celebration`).

const WIDTH := 268.0
const PLATE := 60.0
const HOLD := 3.8
const TAIL := 14.0
const GAP := 18.0  # folga entre a ponta do rabinho e o montinho
const EDGE := 10.0

static var current: FindBubble

var _card: PanelContainer
var _origin := Vector2(-1, -1)
var _below := false
var _timer := 0.0
var _closing := false


## `result` = o dicionário de `GameState.dig`; `piece` = {id, count} de um pedaço de receita da mesma cavada.
static func open(host: Node, result: Dictionary, piece: Dictionary = {}) -> FindBubble:
	if is_instance_valid(current):
		current.queue_free()
	var bubble := FindBubble.new()
	bubble.name = "FindBubble"
	bubble._origin = result.get("origin", Vector2(-1, -1))
	host.add_child(bubble)
	bubble._build(result, piece)
	current = bubble
	return bubble


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 7  # acima do mundo e dos balões (até 6), abaixo do HUD (8) e das folhas (10)


func _build(result: Dictionary, piece: Dictionary) -> void:
	_card = PanelContainer.new()
	_card.name = "FindCard"
	_card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.custom_minimum_size.x = minf(WIDTH, get_viewport_rect().size.x - EDGE * 2.0)
	add_child(_card)

	var art := Control.new()
	art.name = "Art"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(art)
	var frame := StepCardUi.patch("frame", 42, 42)
	frame.name = "Frame"
	frame.scale = Vector2.ONE / 3.0
	art.add_child(frame)
	art.resized.connect(func() -> void: frame.size = art.size.max(Vector2.ONE) * 3.0)
	var sparkle := StepCardUi.pic("sparkle", Vector2(20, 23), "FindSparkle")
	sparkle.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	sparkle.offset_left = -30.0
	sparkle.offset_right = -10.0
	sparkle.offset_top = -8.0
	sparkle.offset_bottom = 15.0
	art.add_child(sparkle)

	var inner := MarginContainer.new()
	inner.name = "Body"
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("margin_left", 16)
	inner.add_theme_constant_override("margin_right", 16)
	inner.add_theme_constant_override("margin_top", 14)
	inner.add_theme_constant_override("margin_bottom", 22)  # a borda de baixo da moldura é mais grossa
	_card.add_child(inner)
	var row := UiKit.hbox(12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(row)

	var fresh: Array = result.get("new", [])
	var item := str(fresh[0]) if not fresh.is_empty() else ""
	var texture: Texture2D = Database.item_icon(item) if item != "" else UiKit.ui_icon(str(result.get("icon", "find_paw")))
	row.add_child(_plate(texture))

	var text := UiKit.vbox(3)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(text)
	var map_done := item.begins_with("map_piece_") and map_pieces() >= 4
	var head_text := "Mapa completo!" if map_done else ("Novo achado!" if item != "" else "O Tiro achou!")
	var head := StepCardUi.wood(head_text, 13, Palette.HONEY_INK)
	head.name = "FindHead"
	text.add_child(head)
	var name_text := Database.item_name(item) if item != "" else str(result.get("label", ""))
	if fresh.size() > 1:
		name_text += " +%d" % (fresh.size() - 1)
	var title := StepCardUi.wood(name_text, 18)
	title.name = "FindName"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(title)

	var chips := HFlowContainer.new()
	chips.name = "FindChips"
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 4)
	for chip: Control in _chips(result, item, piece):
		chips.add_child(chip)
	if chips.get_child_count() > 0:
		text.add_child(chips)

	UiKit.on_tap(_card, _open_album)
	_card.resized.connect(_place)
	_place.call_deferred()
	if Motion.reduced:
		return
	_card.pivot_offset = Vector2(_card.custom_minimum_size.x / 2.0, 60.0)
	Motion.pop_in(_card, Vector2.ONE, 0.7)


## Pílulas de progresso: álbum dos achados (ou pedaços do mapa), novidade liberada e pedaço de receita.
static func _chips(result: Dictionary, item: String, piece: Dictionary) -> Array[Control]:
	var list: Array[Control] = []
	if item.begins_with("map_piece_"):
		list.append(StepCardUi.wood_chip(Database.item_icon("map_piece_1"), "%d/4 do mapa" % map_pieces(), "", Callable(), "FindCount"))
	elif item != "":
		list.append(StepCardUi.wood_chip(UiKit.ui_icon("find_paw"), "%d/16" % GameState.find_album_count(), "", Callable(), "FindCount"))
	var unlock := str(result.get("unlock_label", ""))
	if unlock != "":
		list.append(StepCardUi.wood_chip(null, unlock, "have", Callable(), "FindUnlock"))
	if not piece.is_empty():
		list.append(StepCardUi.wood_chip(Database.item_icon("map_piece_1"), "Receita %d/%d" % [int(piece.get("count", 0)), int(piece.get("total", 3))], "", Callable(), "FindRecipePiece"))
	return list


static func map_pieces() -> int:
	var pieces := 0
	for n in range(1, 5):
		pieces += 1 if GameState.progress.stat("find_item:map_piece_%d" % n) > 0 else 0
	return pieces


static func _plate(texture: Texture2D) -> Control:
	var hero := Control.new()
	hero.name = "FindPlate"
	hero.custom_minimum_size = Vector2(PLATE, PLATE)
	hero.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := TextureRect.new()
	plate.texture = load(HomeUi.DIR + "item_plate.png") as Texture2D
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_SCALE
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(plate)
	StepCardUi.stretch(plate)
	var icon := TextureRect.new()
	icon.name = "FindIcon"
	icon.texture = texture
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var px := 44.0
	if texture != null and texture.get_width() <= 32:
		# Ícone pixel: escala inteira e nítida (16 → 32, 32 → 32).
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		px = texture.get_width() * maxf(1.0, floorf(40.0 / texture.get_width()))
	else:
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hero.add_child(icon)
	icon.set_anchors_preset(Control.PRESET_CENTER)
	icon.offset_left = -px / 2.0
	icon.offset_right = px / 2.0
	icon.offset_top = -px / 2.0
	icon.offset_bottom = px / 2.0
	return hero


## Acima do montinho (rabinho para baixo); sem espaço embaixo do HUD, abaixo dele (rabinho para cima).
func _place() -> void:
	if not is_instance_valid(_card):
		return
	var screen := get_viewport_rect().size
	var card_size := _card.get_combined_minimum_size()
	_card.size = card_size
	var top_limit := float(Hud.HEIGHT) + 6.0
	var bottom_limit := screen.y - 96.0  # acima da barra de abas
	# Montinho fora da tela (a câmera andou): o balão fica no meio, sem rabinho.
	if not Rect2(Vector2(4, top_limit), Vector2(screen.x - 8.0, bottom_limit - top_limit)).has_point(_origin):
		_origin = Vector2(-1, -1)
	var spot := _origin
	if spot.x < 0.0:
		spot = Vector2(screen.x / 2.0, screen.y * 0.55)
	var y := spot.y - GAP - TAIL - card_size.y
	_below = y < top_limit
	if _below:
		y = spot.y + GAP + TAIL
	y = clampf(y, top_limit, maxf(top_limit, bottom_limit - card_size.y))
	var x := clampf(spot.x - card_size.x / 2.0, EDGE, screen.x - EDGE - card_size.x)
	_card.position = Vector2(x, y)
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_card) or _origin.x < 0.0:
		return
	var rect := Rect2(_card.position, _card.size)
	var tip_x := clampf(_origin.x, rect.position.x + 30.0, rect.end.x - 30.0)
	var base_y := rect.position.y + 4.0 if _below else rect.end.y - 8.0
	var tip_y := base_y - TAIL - 4.0 if _below else base_y + TAIL + 4.0
	var points := PackedVector2Array([Vector2(tip_x - 11.0, base_y), Vector2(tip_x + 11.0, base_y), Vector2(tip_x, tip_y)])
	draw_colored_polygon(points, Color("fff3dc"))
	draw_polyline(PackedVector2Array([points[0], points[2], points[1]]), Color("8a5427"), 3.0, true)


func _process(delta: float) -> void:
	if _closing:
		return
	_timer += delta
	if _timer >= HOLD:
		close()


func close() -> void:
	if _closing:
		return
	_closing = true
	if current == self:
		current = null
	if Motion.reduced or not is_instance_valid(_card):
		queue_free()
		return
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	tween.tween_callback(queue_free)


func _open_album() -> void:
	close()
	PetNotebook.open("collection:finds")
