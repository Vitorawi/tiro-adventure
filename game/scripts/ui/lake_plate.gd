extends Control
## Plaquinha do peixe tocado enquanto se mira: nome, raridade, "Para chamar" desenhado, vara e isca certas (✓ ou X, com
## "Trocar"). Tocar fora fecha. Nós (testes): `PlateName`, `PlateTip`, `PlateRod`, `PlateBait`, `PlateSwap`, `PlateGoRod`, `PlateGoBait`.

const INK := Color("4a2408")
const SOFT := Color("7a5126")

var game: LakeGame
var _trick: FishAlmanacTrick
var _down := false


func setup(p_game: LakeGame, id: String, k: float, height_u: float) -> void:
	game = p_game
	scale = Vector2.ONE * k
	size = Vector2(360.0, height_u)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	gui_input.connect(_on_input)
	var def: Dictionary = Database.fishing.fish[id]
	var bait := str(def.bait)
	var panel := Panel.new()
	panel.name = "Plate"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var box := StyleBoxFlat.new()
	box.bg_color = Color("fff3d6")
	box.border_color = Color("9a6430")
	box.set_border_width_all(5)
	box.set_corner_radius_all(22)
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 6
	panel.add_theme_stylebox_override("panel", box)
	panel.position = Vector2(20, clampf(height_u * 0.5 - 178.0, 74.0, maxf(74.0, height_u - 388.0)))
	panel.size = Vector2(320, 320)
	add_child(panel)
	_label(panel, "%s, %s" % [Database.item_name(id), str(def.get("nick", ""))], 20, Rect2(12, 8, 296, 28), INK, "PlateName")
	var badge := LakeArt.rarity_badge(int(def.get("rarity", 0)), Vector2.ZERO, 26.0)
	badge.position = Vector2((320.0 - badge.size.x) * 0.5, 38)
	panel.add_child(badge)
	_trick = FishAlmanacTrick.new()
	_trick.position = Vector2(16, 68)
	_trick.size = Vector2(288, 90)
	panel.add_child(_trick)
	_trick.setup("call", str(def.likes), LakeArt.tex(LakeArt.fish_piece(id)), LakeArt.tex(bait), Motion.reduced)
	var tip := _label(panel, str(def.get("tip_call", "")), 15, Rect2(14, 160, 292, 36), INK, "PlateTip")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_constant_override("line_spacing", -3)
	# Vara e isca: o desenho e o certo (verde) ou o X.
	var rod := GameState.current_rod()
	var rod_ok := GameState.bait_allowed(rod, bait)
	var need := rod if rod_ok else TackleKit.rod_for(bait)
	for other: String in Database.fishing.rods:
		if not rod_ok and GameState.fishing.has_rod(other) and GameState.bait_allowed(other, bait):
			need = other
	var bait_ok := rod_ok and GameState.fishing.bait == bait
	var has_rod := GameState.fishing.has_rod(need)
	var count := GameState.inventory.count(bait)
	var swap := not bait_ok and has_rod and count > 0
	# Cada linha junta o que é, o que falta e o botão que resolve.
	var rod_name := str(Database.fishing.rods[need].name)
	var rod_note := "" if has_rod else str(TackleKit.where("rod", need).text)
	_row(panel, 204.0, "rod", need, rod_name, rod_note, rod_ok, "PlateRod")
	var bait_note := ""
	if count <= 0:
		bait_note = "Acabou · " + str(TackleKit.where("bait", bait).text)
	elif not bait_ok:
		bait_note = "Você tem %d" % count
	_row(panel, 260.0, "bait", bait, TackleKit.name_of("bait", bait), bait_note, bait_ok, "PlateBait")
	if swap:
		_action(panel, 260.0 if rod_ok else 204.0, "Trocar", "PlateSwap", game.use_bait.bind(id))
	if not has_rod:
		_go_action(panel, 204.0, "rod", need, "PlateGoRod")
	if count <= 0:
		_go_action(panel, 260.0, "bait", bait, "PlateGoBait")


func _action(panel: Control, y: float, text: String, node_name: String, action: Callable) -> void:
	var button := FrameCard.button(text, "yellow", 92.0, node_name, action)
	button.position = Vector2(216, y + 2.0)
	panel.add_child(button)


## "Ir": sai da lagoa e leva à loja ou ao "Como fazer".
func _go_action(panel: Control, y: float, kind: String, id: String, node_name: String) -> void:
	var place := TackleKit.where(kind, id)
	if str(place.open) == "":
		return
	_action(panel, y, "Ir", node_name, func() -> void:
		var from := game
		from.leave()
		TackleKit.go(place))


func _row(panel: Control, y: float, kind: String, id: String, text: String, note: String, ok: bool, node_name: String) -> void:
	_picture(panel, TackleKit.icon_of(kind, id), Rect2(12, y + 6, 40, 36))
	_picture(panel, LakeArt.tex("mark_ok" if ok else "mark_x"), Rect2(54, y + 14, 20, 20)).name = node_name + ("_ok" if ok else "_x")
	var title := "Vara" if kind == "rod" else "Isca"
	var line := _label(panel, text if text.begins_with(title) else "%s: %s" % [title, text], 14, Rect2(80, y + (1.0 if note != "" else 12.0), 132, 24), INK, node_name)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	line.clip_text = true
	if note != "":
		var small := _label(panel, note, 12, Rect2(80, y + 25.0, 132, 22), SOFT, node_name + "Note")
		small.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		small.clip_text = true


func _picture(parent: Control, texture: Texture2D, rect: Rect2) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = rect.position
	icon.size = rect.size
	parent.add_child(icon)
	return icon


func _label(parent: Control, text: String, px: int, rect: Rect2, color: Color, node_name: String) -> Label:
	var label := StepCardUi.wood(text, px, color)
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = rect.position
	label.size = rect.size
	parent.add_child(label)
	return label


func _process(delta: float) -> void:
	if _trick != null:
		_trick.tick(delta)


## Fecha só num toque que começou fora (o toque que abriu não conta).
func _on_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_down = true
	elif _down:
		game.close_plate()
