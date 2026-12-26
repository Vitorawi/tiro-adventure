class_name FindBubble
extends Control
## Achado do faro num balão creme junto do buraco, sem tela cheia: o achado grande, com a flor de coisa nova, o nome
## e quanto falta para completar o álbum (ou o mapa). Um balão só por cavada junta tudo o que veio.
## Não bloqueia nada: some sozinho em alguns segundos; tocar leva à Coleção → Achados. Fica abaixo das folhas e do HUD.

const WIDTH := 236.0  # o mínimo; cresce até MAX_WIDTH para o nome caber numa linha
const MAX_WIDTH := 330.0
const NAME_PX := 20
const PLATE := 74.0
const HOLD := 3.8
const TAIL := 14.0
const GAP := 6.0  # folga entre a ponta do rabinho e o achado
const EDGE := 10.0
const ART := 0.3114  # o balão das missões tem 1092 px para 340 de tela
const BALLOON := preload("res://assets/sprites/ui/missions/ui_balloon.png")
const TAIL_ART := preload("res://assets/sprites/ui/missions/ui_tail.png")

static var current: FindBubble

var _card: PanelContainer
var _tail: TextureRect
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
	add_child(_card)

	var art := Control.new()
	art.name = "Art"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(art)
	var frame := NinePatchRect.new()
	frame.name = "Frame"
	frame.texture = BALLOON
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		frame.set_patch_margin(side, 130)
	frame.scale = Vector2.ONE * ART
	art.add_child(frame)
	_tail = TextureRect.new()
	_tail.name = "Tail"
	_tail.texture = TAIL_ART
	_tail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tail.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tail.size = Vector2(30, 17)
	_tail.pivot_offset = _tail.size / 2.0
	art.add_child(_tail)
	art.resized.connect(func() -> void: frame.size = art.size.max(Vector2.ONE) / ART)

	var inner := MarginContainer.new()
	inner.name = "Body"
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("margin_left", 14)
	inner.add_theme_constant_override("margin_right", 20)
	inner.add_theme_constant_override("margin_top", 12)
	inner.add_theme_constant_override("margin_bottom", 18)
	_card.add_child(inner)
	var row := UiKit.hbox(12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(row)

	var fresh: Array = result.get("new", [])
	var item := str(fresh[0]) if not fresh.is_empty() else ""
	var texture: Texture2D = Database.item_icon(item) if item != "" else UiKit.ui_icon(str(result.get("icon", "find_paw")))
	row.add_child(_plate(texture))

	var text := UiKit.vbox(4)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(text)
	if item.begins_with("map_piece_") and map_pieces() >= 4:
		var head := StepCardUi.wood("Mapa completo!", 15, Palette.HONEY_INK)
		head.name = "FindHead"
		text.add_child(head)
	var name_text := Database.item_name(item) if item != "" else str(result.get("label", ""))
	if fresh.size() > 1:
		name_text += " +%d" % (fresh.size() - 1)
	var title := StepCardUi.wood(name_text, NAME_PX)
	title.name = "FindName"
	var wanted := HomeText.width_of(name_text, NAME_PX) + PLATE + 12.0 + 34.0 + 4.0  # vão entre os dois e as margens
	_card.custom_minimum_size.x = minf(clampf(wanted, WIDTH, MAX_WIDTH), get_viewport_rect().size.x - EDGE * 2.0)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(title)
	for line: Control in _lines(result, item, piece):
		text.add_child(line)

	UiKit.on_tap(_card, _open_album)
	_card.resized.connect(_place)
	_place.call_deferred()
	if Motion.reduced:
		return
	_card.pivot_offset = Vector2(_card.custom_minimum_size.x / 2.0, 90.0)
	Motion.pop_in(_card, Vector2.ONE, 0.6)


## O que mais importa saber, uma linha para cada: álbum (ou mapa), novidade liberada e pedaço de receita.
static func _lines(result: Dictionary, item: String, piece: Dictionary) -> Array[Control]:
	var list: Array[Control] = []
	if item.begins_with("map_piece_"):
		list.append(_progress(Database.item_icon("map_piece_1"), map_pieces(), 4, "FindCount"))
	elif _in_album(item):
		list.append(_progress(Marks.art("paw"), GameState.find_album_count(), album_total(), "FindCount"))
	var unlock := str(result.get("unlock_label", ""))
	if unlock != "" and unlock != str(result.get("label", "")):
		var note := StepCardUi.wood(unlock, 15, Palette.GO_INK)
		note.name = "FindUnlock"
		list.append(note)
	if not piece.is_empty():
		list.append(_progress(UiKit.ui_icon("item_map_piece"), int(piece.get("count", 0)), int(piece.get("total", 3)), "FindRecipePiece"))
	return list


static func _in_album(item: String) -> bool:
	return Database.finds.get("album_groups", {}).values().any(func(items: Array) -> bool: return item in items)


static func album_total() -> int:
	var total := 0
	for items: Array in Database.finds.get("album_groups", {}).values():
		total += items.size()
	return total


## Desenho, barrinha e "3/16". A barra cresce do que era para o que ficou.
static func _progress(icon: Texture2D, have: int, total: int, node_name: String) -> Control:
	var line := UiKit.hbox(6)
	line.name = node_name
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := UiKit.icon(icon, 20)
	picture.texture_filter = UiKit.filter_for(icon)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(picture)
	var bar := Control.new()
	bar.name = "Bar"
	bar.custom_minimum_size = Vector2(40, 10)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_meta("fill", float(have) / maxf(total, 1.0) if Motion.reduced else float(maxi(have - 1, 0)) / maxf(total, 1.0))
	bar.draw.connect(func() -> void:
		var trough := StyleBoxFlat.new()
		trough.bg_color = Color("e6cba0")
		trough.set_corner_radius_all(5)
		bar.draw_style_box(trough, Rect2(Vector2.ZERO, bar.size))
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("ff8d5c")
		fill.set_corner_radius_all(5)
		var width := bar.size.x * float(bar.get_meta("fill"))
		if width > 1.0:
			bar.draw_style_box(fill, Rect2(0, 0, maxf(width, 10.0), bar.size.y)))
	line.add_child(bar)
	if not Motion.reduced:
		bar.ready.connect(func() -> void:
			bar.create_tween().tween_method(func(value: float) -> void:
				bar.set_meta("fill", value)
				bar.queue_redraw(), float(bar.get_meta("fill")), float(have) / maxf(total, 1.0), 0.6).set_delay(0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))
	line.add_child(StepCardUi.wood("%d/%d" % [have, total], 15))
	return line


static func map_pieces() -> int:
	var pieces := 0
	for n in range(1, 5):
		pieces += 1 if GameState.progress.stat("find_item:map_piece_%d" % n) > 0 else 0
	return pieces


## O achado grande, com luz atrás e a flor da novidade no canto.
static func _plate(texture: Texture2D) -> Control:
	var hero := Control.new()
	hero.name = "FindPlate"
	hero.custom_minimum_size = Vector2(PLATE, PLATE)
	hero.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.draw.connect(func() -> void: Marks.glow(hero, hero.size / 2.0, Vector2.ONE * PLATE * 0.52, Color("ffcf6b")))
	var icon := TextureRect.new()
	icon.name = "FindIcon"
	icon.texture = texture
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = UiKit.filter_for(texture)
	# Ícone pixel: escala inteira e nítida (16 → 64, 32 → 64).
	var px := 60.0
	if texture != null and UiKit.is_pixel(texture):
		px = texture.get_width() * maxf(1.0, floorf(66.0 / texture.get_width()))
	hero.add_child(icon)
	icon.set_anchors_preset(Control.PRESET_CENTER)
	icon.offset_left = -px / 2.0
	icon.offset_right = px / 2.0
	icon.offset_top = -px / 2.0
	icon.offset_bottom = px / 2.0
	Marks.pin_novelty(hero, Vector2(PLATE - 8.0, 8.0), 30.0)
	return hero


## Acima do buraco (rabinho para baixo); sem espaço embaixo do HUD, abaixo dele (rabinho para cima).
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
		y = spot.y + 80.0 + GAP + TAIL  # embaixo do buraco inteiro, sem tapar o Tiro
	y = clampf(y, top_limit, maxf(top_limit, bottom_limit - card_size.y))
	var x := clampf(spot.x - card_size.x / 2.0, EDGE, screen.x - EDGE - card_size.x)
	_card.position = Vector2(x, y)
	_tail.visible = _origin.x >= 0.0
	_tail.position = Vector2(clampf(_origin.x - x, 40.0, card_size.x - 40.0) - 15.0, -13.0 if _below else card_size.y - 10.0)
	_tail.flip_v = not _below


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
