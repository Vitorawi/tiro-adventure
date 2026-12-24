extends Control
## Plaquinha do peixe tocado enquanto se mira: nome, "Para chamar" desenhado e a isca certa (com "Trocar"). Tocar fora
## fecha. Nós (testes): `PlateName`, `PlateTip`, `PlateBait`, `PlateSwap`.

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
	panel.position = Vector2(20, clampf(height_u * 0.5 - 130.0, 80.0, height_u - 300.0))
	panel.size = Vector2(320, 244)
	add_child(panel)
	_label(panel, "%s, %s" % [Database.item_name(id), str(def.get("nick", ""))], 20, Rect2(12, 10, 296, 30), INK, "PlateName")
	_trick = FishAlmanacTrick.new()
	_trick.position = Vector2(16, 44)
	_trick.size = Vector2(288, 110)
	panel.add_child(_trick)
	_trick.setup("call", str(def.likes), LakeArt.tex(LakeArt.fish_piece(id)), LakeArt.tex(bait), Motion.reduced)
	var tip := _label(panel, str(def.get("tip_call", "")), 15, Rect2(14, 154, 292, 36), INK, "PlateTip")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_constant_override("line_spacing", -3)
	var ready := GameState.fishing.bait == bait and GameState.bait_allowed(GameState.current_rod(), bait)
	var can := GameState.inventory.count(bait) > 0 and not TackleKit.rod_for(bait).is_empty()
	var rod_ok := false
	for rod: String in Database.fishing.rods:
		rod_ok = rod_ok or (GameState.fishing.has_rod(rod) and GameState.bait_allowed(rod, bait))
	var icon := TextureRect.new()
	icon.texture = TackleKit.icon_of("bait", bait)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(14, 194)
	icon.size = Vector2(44, 40)
	panel.add_child(icon)
	var note := "Isca certa na linha" if ready else TackleKit.name_of("bait", bait)
	if not ready and not rod_ok:
		note = str(TackleKit.ROD_NEEDS.get(TackleKit.rod_for(bait), "Outra vara"))
	elif not ready and not can:
		note = "Sem " + TackleKit.name_of("bait", bait).to_lower()
	var line := _label(panel, note, 16, Rect2(64, 198, 140 if not ready else 240, 32), Color("2c8a3a") if ready else INK, "PlateBait")
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if not ready and rod_ok and can:
		var swap := FrameCard.button("Trocar", "yellow", 100.0, "PlateSwap", game.use_bait.bind(id))
		swap.position = Vector2(206, 190)
		panel.add_child(swap)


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
