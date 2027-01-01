class_name FindBubble
extends Control
## Achado do faro num balão junto do buraco, sem tela cheia: o achado grande salta por cima da borda, o nome embaixo e
## os quatro lugares da coleção daquele mundo (ou os quatro pedaços do mapa), com o novo entrando no dele.
## Um balão só por cavada junta tudo o que veio. Não bloqueia nada: some sozinho em alguns segundos ou na hora,
## ao tocar em qualquer lugar fora dele (o toque segue valendo lá); tocar nele leva à Coleção → Achados. Fica abaixo das folhas e do HUD.

const MIN_WIDTH := 224.0
const MAX_WIDTH := 316.0
const SIDE := 28.0  # respiro dos lados: nada encosta na borda
const NAME_PX := 20
const HERO := 92.0  # o achado
const HEAD := 50.0  # quanto dele passa por cima da borda
const SLOT := 40.0
const HOLD := 4.2
const TAIL := 14.0
const GAP := 6.0  # folga entre a ponta do rabinho e o achado
const EDGE := 10.0
const RADIUS := 26.0
const RIM := Color("6b3a1c")
const PAPER_TOP := Color("fffdf6")
const PAPER_LOW := Color("ffeccd")
const WELL := Color("f3d9ae")

static var current: FindBubble

var _card: PanelContainer
var _paper: Control
var _hero: Control
var _tail_x := -1.0  # no espaço do cartão; negativo = sem rabinho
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
	var fresh: Array = result.get("new", [])
	var item := str(fresh[0]) if not fresh.is_empty() else ""
	var name_text := Database.item_name(item) if item != "" else str(result.get("label", ""))
	if fresh.size() > 1:
		name_text += " +%d" % (fresh.size() - 1)

	_card = PanelContainer.new()
	_card.name = "FindCard"
	_card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_card)
	_paper = Control.new()
	_paper.name = "Paper"
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.draw.connect(_draw_paper)
	_card.add_child(_paper)

	var inner := MarginContainer.new()
	inner.name = "Body"
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("margin_left", int(SIDE))
	inner.add_theme_constant_override("margin_right", int(SIDE))
	inner.add_theme_constant_override("margin_top", int(HERO - HEAD) + 8)
	inner.add_theme_constant_override("margin_bottom", 18)
	_card.add_child(inner)
	var column := UiKit.vbox(8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(column)

	var wanted := maxf(HomeText.width_of(name_text, NAME_PX) + 4.0, SLOT * 4.0 + 30.0) + SIDE * 2.0
	_card.custom_minimum_size.x = minf(clampf(wanted, MIN_WIDTH, MAX_WIDTH), get_viewport_rect().size.x - EDGE * 2.0)
	_line(column, name_text, NAME_PX, Palette.WOOD_INK, "FindName")
	for part: Control in _parts(result, item):
		column.add_child(part)
	if not piece.is_empty():
		_line(column, "Pedaço de receita %d/%d" % [int(piece.get("count", 0)), int(piece.get("total", 3))], 15, Palette.WOOD_INK, "FindRecipePiece")

	var texture := picture(item) if item != "" else QuestArt.icon(str(result.get("icon", "find_paw")))
	_hero = _make_hero(texture)
	_paper.add_child(_hero)

	UiKit.on_tap(_card, _open_album)
	_card.resized.connect(_place)
	_place.call_deferred()
	if Motion.reduced:
		return
	_card.pivot_offset = Vector2(_card.custom_minimum_size.x / 2.0, 120.0)
	Motion.pop_in(_card, Vector2.ONE, 0.6)
	# O achado chega um tiquinho depois do papel e assenta.
	_hero.scale = Vector2.ONE * 0.2
	_hero.create_tween().tween_property(_hero, "scale", Vector2.ONE, 0.5).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func _line(column: Control, text: String, px: int, color: Color, node_name: String) -> Label:
	var label := StepCardUi.wood(text, px, color)
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)
	return label


## Embaixo do nome: o que abriu ou os lugares da coleção e, quando ela fecha, a festa em uma linha.
static func _parts(result: Dictionary, item: String) -> Array[Control]:
	var list: Array[Control] = []
	var holder := UiKit.vbox(0)
	var group := _group(item)
	if not group.is_empty():
		list.append(_slots(group, item))
		if group.all(func(id: String) -> bool: return GameState.progress.stat("find_item:" + id) > 0):
			var done := "Mapa completo!" if item.begins_with("map_piece_") else "Coleção completa!"
			list.append(_line(holder, done, 16, Palette.GO_INK, "FindHead"))
	var unlock := str(result.get("unlock_label", ""))
	if unlock != "" and unlock != str(result.get("label", "")):
		list.append(_line(holder, unlock, 16, Palette.GO_INK, "FindUnlock"))
	for line: Control in list:
		if line.get_parent() == holder:
			holder.remove_child(line)
	holder.free()
	return list


## Os quatro companheiros do achado: os pedaços do mapa ou os tesouros do mesmo mundo.
static func _group(item: String) -> Array:
	if item.begins_with("map_piece_"):
		return range(1, 5).map(func(n: int) -> String: return "map_piece_%d" % n)
	for items: Array in Database.finds.get("album_groups", {}).values():
		if item in items:
			return items
	return []


## O desenho ilustrado do achado; cada pedaço do mapa tem o seu.
static func picture(item: String) -> Texture2D:
	return Marks.art("map_" + item.trim_prefix("map_piece_")) if item.begins_with("map_piece_") else QuestArt.item(item)


## Um lugar para cada um: o que já tem, colorido; o que falta, só a sombra. O novo entra por último, com brilho.
static func _slots(group: Array, item: String) -> Control:
	var row := UiKit.hbox(10)
	row.name = "FindCount"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id: String in group:
		var slot := Control.new()
		slot.name = "Slot_" + id
		slot.custom_minimum_size = Vector2.ONE * SLOT
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.draw.connect(func() -> void:
			slot.draw_circle(slot.size / 2.0, SLOT / 2.0, WELL, true, -1.0, true))
		var have: bool = GameState.progress.stat("find_item:" + id) > 0
		slot.set_meta("have", have)
		var art := _art(picture(id), SLOT * 0.78)
		slot.add_child(art)
		art.position = Vector2.ONE * SLOT * 0.11
		if not have:
			art.modulate = Color(0.42, 0.22, 0.08, 0.27)
			art.self_modulate = Color(0.0, 0.0, 0.0)
		elif id == item and not Motion.reduced:
			art.scale = Vector2.ZERO
			art.ready.connect(func() -> void:
				art.create_tween().tween_property(art, "scale", Vector2.ONE, 0.45).set_delay(0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
		row.add_child(slot)
	return row


static func _art(texture: Texture2D, px: float) -> TextureRect:
	var art := TextureRect.new()
	art.texture = texture
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = UiKit.filter_for(texture)
	art.size = Vector2.ONE * px
	art.pivot_offset = art.size / 2.0
	return art


## O achado por cima da borda, com brilhos brancos que piscam em volta (nada de luz amarela nem flor).
func _make_hero(texture: Texture2D) -> Control:
	var hero := Control.new()
	hero.name = "FindPlate"
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.size = Vector2.ONE * HERO
	hero.pivot_offset = hero.size / 2.0
	# Desenho ainda em pixel: escala inteira e nítida (32 → 64).
	var px := HERO
	if texture != null and UiKit.is_pixel(texture):
		px = texture.get_width() * maxf(1.0, floorf(72.0 / texture.get_width()))
	var art := _art(texture, px)
	art.name = "FindIcon"
	art.position = (hero.size - art.size) / 2.0
	hero.add_child(art)
	var glints := Control.new()
	glints.name = "Glints"
	glints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(glints)
	glints.draw.connect(func() -> void:
		for spot: Array in [[Vector2(4, 24), 0.0, 8.0], [Vector2(90, 12), 0.35, 10.0], [Vector2(97, 54), 0.7, 6.5]]:
			var beat := 0.75 if Motion.reduced else maxf(0.0, sin((_timer * 0.8 + float(spot[1])) * TAU))
			Marks.glint(glints, spot[0], float(spot[2]) * beat + 2.0, Color(RIM, beat * 0.75))
			Marks.glint(glints, spot[0], float(spot[2]) * beat, Color(Color.WHITE, beat)))
	return hero


## Papel creme com contorno, numa forma só (o rabinho faz parte dela).
func _draw_paper() -> void:
	var size_now := _paper.size
	var line := PackedVector2Array()
	for corner in 4:
		var center := Vector2(RADIUS if corner in [0, 3] else size_now.x - RADIUS, RADIUS if corner < 2 else size_now.y - RADIUS)
		for step in 11:
			line.append(center + Vector2.from_angle(PI + corner * PI / 2.0 + step * PI / 20.0) * RADIUS)
		if corner == 2 and _tail_x >= 0.0:
			line.append_array([Vector2(_tail_x + 13.0, size_now.y), Vector2(_tail_x + 2.0, size_now.y + TAIL - 1.0),
				Vector2(_tail_x - 2.0, size_now.y + TAIL - 1.0), Vector2(_tail_x - 13.0, size_now.y)])
	var colors := PackedColorArray()
	for point in line:
		colors.append(PAPER_TOP.lerp(PAPER_LOW, clampf(point.y / maxf(size_now.y, 1.0), 0.0, 1.0)))
	_paper.draw_set_transform(Vector2(0, 4))
	_paper.draw_colored_polygon(line, Color(RIM, 0.28))
	_paper.draw_set_transform(Vector2.ZERO)
	_paper.draw_polygon(line, colors)
	line.append(line[0])
	line.append(line[1])
	_paper.draw_polyline(line, RIM, 3.5, true)


## Acima do buraco, com o rabinho apontando para ele; sem espaço embaixo do HUD, abaixo dele e sem rabinho.
func _place() -> void:
	if not is_instance_valid(_card):
		return
	var screen := get_viewport_rect().size
	var card_size := _card.get_combined_minimum_size()
	_card.size = card_size
	var top_limit := float(Hud.HEIGHT) + 6.0 + HEAD  # o achado passa por cima da borda
	var bottom_limit := screen.y - 96.0  # acima da barra de abas
	# Montinho fora da tela (a câmera andou): o balão fica no meio, sem rabinho.
	if not Rect2(Vector2(4, top_limit - HEAD), Vector2(screen.x - 8.0, bottom_limit - top_limit + HEAD)).has_point(_origin):
		_origin = Vector2(-1, -1)
	var spot := _origin
	if spot.x < 0.0:
		spot = Vector2(screen.x / 2.0, screen.y * 0.55)
	var y := spot.y - GAP - TAIL - card_size.y
	_below = y < top_limit
	if _below:
		y = spot.y + 80.0 + GAP + HEAD  # embaixo do buraco inteiro, sem tapar o Tiro
	y = clampf(y, top_limit, maxf(top_limit, bottom_limit - card_size.y))
	var x := clampf(spot.x - card_size.x / 2.0, EDGE, screen.x - EDGE - card_size.x)
	_card.position = Vector2(x, y)
	_hero.position = Vector2((card_size.x - HERO) / 2.0, -HEAD)
	_tail_x = clampf(_origin.x - x, RADIUS + 18.0, card_size.x - RADIUS - 18.0) if _origin.x >= 0.0 and not _below else -1.0
	_paper.queue_redraw()


func _process(delta: float) -> void:
	if _closing:
		return
	_timer += delta
	if not Motion.reduced and _hero != null:
		_hero.get_node("Glints").queue_redraw()
	if _timer >= HOLD:
		close()


## Tocou fora: fecha na hora, sem gastar o toque.
func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	var touch := event as InputEventScreenTouch
	if _closing or not is_instance_valid(_card) or not ((click != null and click.pressed) or (touch != null and touch.pressed)):
		return
	var at: Vector2 = click.position if click != null else touch.position
	if not _card.get_global_rect().merge(_hero.get_global_rect()).has_point(at):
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
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.12)
	tween.tween_callback(queue_free)


func _open_album() -> void:
	close()
	PetNotebook.open("collection:finds")
