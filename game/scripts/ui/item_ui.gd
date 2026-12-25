class_name ItemUi
extends RefCounted
## Peças da antiga tela do item que outras telas ainda usam: a moldura `item_frame` com a placa e o X (`_overlay`), a medida
## da folha, a largura de um texto e as ações de um item no Caderninho (`_actions`). O item da Mochila mora na `BagPage`.
## As imagens `item_*.png` vêm de `tools/item_art.gd` (~3x: os NinePatch usam escala 1/3, então moram num Control comum).

const FRAME_MARGINS := Vector4i(380, 310, 382, 252)  # esq, topo, dir, base (px guardados, 3x)
const SIDE := 2.0
const IN_L := 24.5             # borda da moldura até o miolo de madeira clara (px de exibição)
const IN_R := 22.0
const TOP := 100.0             # topo da moldura até o cartão (abaixo da placa)
const BOTTOM := 46.0           # fim dos painéis até a base da moldura (as flores ficam abaixo)
const GAP := 8.0               # folga entre o cartão e os painéis, e entre os dois painéis
const TAIL := 6.0
const PLAQUE_X := 85.0         # texto da placa: folga até a moldura de cada lado (centrado)
const PLAQUE_Y := 38.0
const PLAQUE_BASE := 82.0
const CLOSE_BOX := Vector4(-46.0, 48.0, -2.0, 92.0)
# Cartão
const PLATE := 76.0
# Painéis
const PANEL_SIDE := 13.0
const GUTTER := 8.0
const GREEN_OUTLINE := Color("2b5560")


static func tex(file: String) -> Texture2D:
	return load(HomeUi.DIR + "item_" + file + ".png") as Texture2D


static func _font(px: int) -> Font:
	return HomeUi.theme(px).default_font


static func _text_w(text: String, px: int) -> float:
	return _font(px).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


static func _screen() -> Vector2:
	return (Engine.get_main_loop() as SceneTree).root.get_visible_rect().size


static func panel_width() -> float:
	return minf(_screen().x - SIDE * 2.0, SellUi.MAX_WIDTH)


static func _overlay(width: float, title: String) -> Control:
	var layer := Control.new()
	layer.name = "Overlay"
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var avail := width - PLAQUE_X * 2.0
	var px := 22
	for candidate in [22, 20, 18, 16, 14]:
		px = candidate
		if _text_w(title, candidate) <= avail:
			break
	var plaque := MissionUi.text(title, px, Palette.WOOD_CREAM, 3)
	plaque.name = "ItemTitle"
	plaque.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plaque.clip_text = true
	plaque.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	layer.add_child(plaque)
	SellUi.place(plaque, 0.0, PLAQUE_X, 1.0, -PLAQUE_X, 0.0, PLAQUE_Y, 0.0, PLAQUE_BASE)
	var close := BagUi.plain_button(func() -> void: Events.sheet_close_requested.emit())
	close.name = "CloseButton"
	close.custom_minimum_size = Vector2(44, 44)
	var picture := SellUi.soft(TextureRect.new())
	picture.texture = MissionUi.tex("close")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	close.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	picture.offset_left = -19.0
	picture.offset_right = 19.0
	picture.offset_top = -19.0
	picture.offset_bottom = 19.0
	close.pressed.connect(func() -> void: Motion.bounce(picture))
	layer.add_child(close)
	SellUi.place(close, 1.0, CLOSE_BOX.x, 1.0, CLOSE_BOX.z, 0.0, CLOSE_BOX.y, 0.0, CLOSE_BOX.w)
	return layer


## Ações possíveis, na ordem de prioridade (a primeira vira o botão verde-água; "Vender" é sempre o amarelo).
static func _actions(id: String, item: Dictionary, amount: int, price: int) -> Dictionary:
	var actions: Array[Dictionary] = []
	var lock := ""
	var growth_delivery := false
	for req: Dictionary in GameState.growth_info().requirements:
		if req.type == "deliver" and str(req.item) == id and not req.done:
			growth_delivery = true
	if growth_delivery and amount > 0:
		actions.append({"name": "GiveGrowth_" + id, "text": "Dar", "fn": GrowthUi._deliver.bind(id)})
	elif item.has("feed") and amount > 0:
		actions.append({"name": "GiveFood_" + id, "text": "Dar ao Tiro", "fn": func() -> void:
			SheetBuilder.request_food(id)})
	if bool(item.get("toy", false)) and amount > 0:
		if GameState.give_toy_error(id) == "":
			actions.append({"name": "GiveToy_" + id, "text": "Dar ao Tiro", "fn": func() -> void:
				var reason := GameState.give_toy(id)
				if reason == "":
					Events.sheet_close_requested.emit()
				Events.toast_requested.emit(reason if reason != "" else "Foi para o cesto de brinquedos")})
		elif not GameState.house_has("toy_basket"):
			lock = "Chega com o cesto de brinquedos"
	if str(item.get("category", "")) == "keepsake" and actions.is_empty():  # com "Dar" à mão, o "Ir" só desviaria do caminho
		actions.append({"name": "KeepsakeGo", "text": "Ir", "fn": GrowthUi.open})
	if price > 0 and amount > 0 and GameState.ato2_done():  # sem moeda nem banca antes do capítulo 2
		var place := Database.place_with_panel("sell")
		if place[0] != "" and Places.world_error(place[0]) == "":
			actions.append({"name": "SellItem", "text": "Vender", "gold": true, "fn": Places.go.bind({"world": place[0], "place": "market:sell"})})
	return {"list": actions, "lock": lock}
