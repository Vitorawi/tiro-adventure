class_name WalksUi
extends RefCounted
## Entrada da folha "Passeios" (portão da Praça) e da entrada da Trilha. A tela vive em `WalkMenuUi` (molde v2: `FramePanel`, cartões
## `cv_card`, detalhe de cada caminho); aqui ficam os pontos de entrada, a lista de caminhos liberados, o parceiro escolhido e as
## peças de "Pode achar:" que o Diário de passeios ainda usa (`ProgressionUi.walk_exclusives`).
## Só monta; as regras ficam no `GameState`.

const PLATE := 44.0                    # alvo de toque do achado (o pratinho desenhado tem DRAWN)
const DRAWN := 38.0
const LABEL_W := 62.0                  # "Pode achar:"
const BAND := Color("f3dcb8")
const BAND_EDGE := Color("d9b07a")
const GOLD := Color("e8a33a")
const EDGE := Color("b97a45")

## "Chamar de volta" pede dois toques: vale até este instante (Unix).
static func _armed_until() -> float:
	return float(Engine.get_meta("walks_cancel_armed", 0.0))


static func _arm(value: float) -> void:
	Engine.set_meta("walks_cancel_armed", value)


# --- Entrada -------------------------------------------------------------------------------

## Caminho pedido pelo "Ir" de uma missão: vem primeiro na lista e leva o botão principal.
static var focus_route := ""


static func build() -> Control:
	GameState.note_screen_opened("walks")
	return WalkMenuUi.board()


## Entrada da trilha (Praça): a mesma folha, só com o cartão de um caminho (a Trilha do Bosque), aberto ou bloqueado.
static func trail_panel() -> Control:
	return WalkMenuUi.board("forest_trail")


## A folha já aberta no detalhe de um caminho (atalho dos medalhões de nível).
static func detail_board(route: String) -> Control:
	return WalkMenuUi.board("", route)


## Passeios liberados (do mais curto ao mais longo) e só os 2 próximos bloqueados.
static func _lists() -> Dictionary:
	var open: Array[String] = []
	var closed: Array[String] = []
	for id: String in Database.walks.get("walks", {}):
		if bool(Database.walks.walks[id].get("hidden_list", false)) and not GameState.walk_listed_later(id):
			continue
		if GameState.walk_lock_error(id) == "":
			open.append(id)
		elif closed.size() < 2:
			closed.append(id)
	open.sort_custom(func(a: String, b: String) -> bool:
		return int(Database.walks.walks[a].seconds) < int(Database.walks.walks[b].seconds))
	return {"open": open, "closed": closed}


# --- Passeio em dupla (degrau 4) -------------------------------------------------------------

## Amigo escolhido para ir junto (só vale na sessão); "" = sozinhos. Some se deixou de ser parceiro possível.
static func chosen_buddy() -> String:
	var id := str(Engine.get_meta("leash_buddy", ""))
	return id if id != "" and id in GameState.leash_buddies() else ""


static func choose_buddy(id: String) -> void:
	Engine.set_meta("leash_buddy", id)
	Events.state_changed.emit()


# --- "Pode achar:" -------------------------------------------------------------------------

## Achados possíveis do caminho: materiais, o apetrecho raro e (se liberado) o lendário. `have` = já tem.
static func _finds(id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: String in ProgressionUi.walk_materials(id):
		result.append({"kind": "material", "id": item, "name": Database.item_name(item), "icon": Database.item_icon(item), "have": GameState.progress.stat("walk_item:" + item) > 0})
	var rare := str(GameState.walk_def(id).get("loot", {}).get("rare", {}).get("collection", ""))
	if rare != "":
		result.append({"kind": "rare", "id": rare, "name": Database.item_name(rare), "icon": UiKit.ui_icon(str(Database.collections.get(rare, {}).get("icon", ""))), "have": GameState.progress.collection.has(rare)})
	var legendary: Dictionary = Database.walks.get("legendary", {})
	if not legendary.is_empty() and GameState.progress.feature_unlocked("legendary_walks") and GameState.requirement_error(legendary.get("requirements", {})) == "":
		var pick := ""
		var have := true
		for piece: String in legendary.get("collections", []):
			pick = piece
			if not GameState.progress.collection.has(piece):
				have = false
				break
		if pick != "":
			result.append({"kind": "legend", "id": pick, "name": Database.item_name(pick), "icon": UiKit.ui_icon(str(Database.collections.get(pick, {}).get("icon", ""))), "have": have})
	return result


static func _strip_rows(count: int, width: float) -> int:
	var rows := 1
	var x := LABEL_W
	for i in count:
		if x + PLATE > width:
			rows += 1
			x = 0.0
		x += PLATE
	return rows


static func _strip(finds: Array[Dictionary]) -> Control:
	var band := PanelContainer.new()
	band.name = "WalkFinds"
	band.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := StyleBoxFlat.new()
	style.bg_color = BAND
	style.border_color = BAND_EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	band.add_theme_stylebox_override("panel", style)
	var flow := HFlowContainer.new()
	flow.name = "WalkExclusives"
	flow.add_theme_constant_override("h_separation", 0)
	flow.add_theme_constant_override("v_separation", 0)
	flow.mouse_filter = Control.MOUSE_FILTER_PASS
	var label := StationWood.text("Pode achar:", 12)
	label.name = "FindsLabel"
	label.custom_minimum_size = Vector2(LABEL_W, PLATE)
	flow.add_child(label)
	for entry in finds:
		flow.add_child(_find_cell(entry))
	band.add_child(flow)
	return band


## Pratinho colorido do achado. ✓ = já tem; "?" = ainda não; estrela = raro; borda dourada = lendário.
static func _find_cell(entry: Dictionary) -> Control:
	var kind := str(entry.kind)
	var have := bool(entry.have)
	var cell := BagUi.plain_button(func() -> void:
		Events.toast_requested.emit("%s · %s" % [str(entry.name), "você já tem" if have else "ainda não achou"]))
	cell.custom_minimum_size = Vector2(PLATE, PLATE)
	cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cell.name = {"material": "Material_", "rare": "Rare_", "legend": "Legend_"}[kind] + str(entry.id)
	var visual := Control.new()
	visual.name = "Visual"
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(visual)
	SellUi.place(visual, 0.5, -DRAWN / 2.0, 0.5, DRAWN / 2.0, 0.5, -DRAWN / 2.0, 0.5, DRAWN / 2.0)
	var plate := SellUi.soft(TextureRect.new())
	plate.texture = ItemUi.tex("plate")
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_SCALE
	visual.add_child(plate)
	StepCardUi.stretch(plate)
	var icon_texture: Texture2D = entry.icon
	if icon_texture != null:
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.texture = icon_texture
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var px := 32.0
		if icon_texture.get_width() <= 32:
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # 32 em 32: pixel exato
		else:
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			px = 30.0
		visual.add_child(icon)
		SellUi.place(icon, 0.5, -px / 2.0, 0.5, px / 2.0, 0.5, -px / 2.0, 0.5, px / 2.0)
	if kind != "material":
		var ring := Panel.new()
		ring.name = "Gold"
		var edge := StyleBoxFlat.new()
		edge.bg_color = Color(0, 0, 0, 0)
		edge.border_color = GOLD
		edge.set_border_width_all(3 if kind == "legend" else 2)
		edge.set_corner_radius_all(int(DRAWN / 2.0))
		if kind == "legend":
			edge.shadow_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.6)
			edge.shadow_size = 4
		ring.add_theme_stylebox_override("panel", edge)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		visual.add_child(ring)
		StepCardUi.stretch(ring)
		var star := UiKit.icon(UiKit.ui_icon("rare_star"), 14)
		star.name = "RareStar"
		star.texture_filter = UiKit.filter_for(star.texture)
		visual.add_child(star)
		SellUi.place(star, 0.0, -3.0, 0.0, 11.0, 0.0, -3.0, 0.0, 11.0)
	if have:
		var medal := StepCardUi.done_medal(15.0, "Have")
		visual.add_child(medal)
		SellUi.place(medal, 1.0, -13.0, 1.0, 2.0, 1.0, -13.0, 1.0, 2.0)
	else:
		var mark := PanelContainer.new()
		mark.name = "Unknown"
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dot := StyleBoxFlat.new()
		dot.bg_color = Color("f3cf98")
		dot.border_color = EDGE
		dot.set_border_width_all(1)
		dot.set_corner_radius_all(8)
		mark.add_theme_stylebox_override("panel", dot)
		var question := StationWood.text("?", 11)
		question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.add_child(question)
		visual.add_child(mark)
		SellUi.place(mark, 1.0, -13.0, 1.0, 2.0, 1.0, -13.0, 1.0, 2.0)
	cell.pressed.connect(func() -> void: Motion.bounce(plate))
	return cell
