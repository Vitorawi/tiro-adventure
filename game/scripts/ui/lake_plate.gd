extends Control
## Plaquinha do peixe tocado enquanto se mira: nome, raridade, "Para chamar" desenhado, vara e isca certas (✓ ou X, com
## "Trocar"). Tocar fora fecha. Nós (testes): `PlateName`, `PlateTip`, `PlateRod`, `PlateBait`, `PlateSwap`, `PlateWhere`.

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
	panel.position = Vector2(20, clampf(height_u * 0.5 - 170.0, 74.0, maxf(74.0, height_u - 372.0)))
	panel.size = Vector2(320, 306)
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
	var rod_note := str(Database.fishing.rods[need].name)
	if not has_rod:
		rod_note = str(TackleKit.ROD_NEEDS.get(need, "Outra vara"))
	var bait_note := TackleKit.name_of("bait", bait)
	if count <= 0:
		bait_note = "Sem " + bait_note.to_lower()
	_row(panel, 202.0, "rod", need, rod_note, rod_ok, "PlateRod")
	_row(panel, 244.0, "bait", bait, bait_note, bait_ok, "PlateBait")
	if not bait_ok:
		if has_rod and count > 0:
			var swap := FrameCard.button("Trocar", "yellow", 92.0, "PlateSwap", game.use_bait.bind(id))
			swap.position = Vector2(214, 224)
			panel.add_child(swap)
		else:
			var missing: Dictionary = TackleKit.where("rod", need) if not has_rod else TackleKit.where("bait", bait)
			var note := _label(panel, str(missing.text), 13, Rect2(14, 282, 292, 20), SOFT, "PlateWhere")
			note.clip_text = true


func _row(panel: Control, y: float, kind: String, id: String, text: String, ok: bool, node_name: String) -> void:
	_picture(panel, TackleKit.icon_of(kind, id), Rect2(12, y, 40, 36))
	_picture(panel, LakeArt.tex("mark_ok" if ok else "mark_x"), Rect2(56, y + 8, 20, 20)).name = node_name + ("_ok" if ok else "_x")
	var title := "Vara" if kind == "rod" else "Isca"
	var line := _label(panel, "%s: %s" % [title, text], 14, Rect2(82, y, 128, 38), INK, node_name)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_constant_override("line_spacing", -3)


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
