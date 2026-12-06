class_name AnimalShopUi
extends RefCounted
## Loja de animais (galinheiro e curral) no visual v2: tela `FramePanel` (ver `ShopV2`) com a barra de capacidade do abrigo
## (`CookV2.progress_bar`), grade de 2 colunas de cartões `cv_card` (animal num disco bege em escala nítida, nome, preço com
## moeda, "×N") que rola, e a tábua fixa embaixo com o amarelo "Ver meus animais" (e, com o abrigo cheio, a ampliação).
## Só monta; as regras ficam no `GameState` (`buy_animal`, `buy_animal_error`, `animal_price`).
## Nós preservados: `AnimalGrid`, `AnimalCard_<id>`, `Buy_<id>` (o cartão é o botão) ou `Locked_Buy_<id>` (meta `reason`),
## `CapacityLabel`, `Owned`, `PricePill`, `LockPill`, `ViewAnimals`, `AnimalExpand`.

const DISC := 68.0
const FIGURE_MARGIN := 2.5   # folga do animal até a borda do disco
const CARD_H := 156.0
const GAP := 8.0
const BAR_H := 14.0
const DISC_BG := Color("f7e3bd")
const DISC_EDGE := Color("e6c58a")


static func tex(file: String) -> Texture2D:
	return load(HomeUi.DIR + "animalshop_" + file + ".png") as Texture2D


static func animal_ids(station_id: String) -> Array[String]:
	var ids: Array[String] = []
	for id: String in Database.animals:
		if str(Database.animals[id].station) == station_id:
			ids.append(id)
	return ids


## Ampliação de lugares ainda por comprar quando o abrigo está cheio ("" = não mostra a linha).
static func _expansion(station_id: String) -> String:
	if GameState.animal_count(station_id) < GameState.animal_capacity(station_id):
		return ""
	var pending := GameState.animal_pending_expansions(station_id)
	return pending[0] if not pending.is_empty() else ""


## Falta recolher produtos: abre o "Como fazer" do primeiro; outros motivos viram aviso.
static func _explain(station_id: String, animal: Dictionary, error: String) -> void:
	var produced: Dictionary = animal.get("requirements", {}).get("produced", {})
	for item_id: String in produced:
		if GameState.progress.stat("produce:" + item_id) < int(produced[item_id]):
			TaskHelp.open("item", item_id)
			return
	Events.toast_requested.emit(error)


## Retângulo dos pixels visíveis (alfa > 0) do sprite, em px do próprio sprite.
static func opaque_rect(texture: Texture2D) -> Rect2i:
	return texture.get_image().get_used_rect()


## Posição (centro do retângulo visível) dentro do disco e se todo pixel visível, na escala `factor`, cabe no círculo do disco.
static func _fits(texture: Texture2D, factor: float) -> bool:
	var image := texture.get_image()
	var used := image.get_used_rect()
	var center := Vector2(used.position) + Vector2(used.size) / 2.0
	var radius := DISC / 2.0 - FIGURE_MARGIN
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			if image.get_pixel(x, y).a < 0.1:
				continue
			# canto mais distante do pixel (cada pixel vira um quadrado de `factor` px)
			var offset := (Vector2(x, y) + Vector2(0.5, 0.5) - center) * factor
			if offset.length() + factor * 0.7072 > radius:
				return false
	return true


## Escala comum a todos os animais do abrigo: o maior fator em que todo animal fica inteiro dentro do círculo do disco
## com folga. Inteiro = nítido (pixel); fracionário = filtro suave.
static func figure_scale(station_id: String) -> float:
	var textures: Array[Texture2D] = []
	for id in animal_ids(station_id):
		textures.append(load(str(Database.animals[id].sprite)) as Texture2D)
	# Inteiros primeiro (nítido); entre eles, passos de 0,1 com filtro suave para o bicho não ficar minúsculo no disco.
	var candidates: Array[float] = [4.0, 3.0, 2.0]
	for step in range(19, 9, -1):
		candidates.append(step * 0.1)
	for step in range(19, 2, -1):
		candidates.append(step * 0.05)
	for factor in candidates:
		var ok := true
		for texture in textures:
			if not _fits(texture, factor):
				ok = false
				break
		if ok:
			return factor
	return 0.15



# --- Tela v2 -------------------------------------------------------------------------------

static func build(station_id: String) -> Control:
	var model := {"scroll": 0}
	var live := SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		var body := ShopV2.body(box, "AnimalShopBoard")
		var cw := body.size.x - ShopV2.SIDE
		var data: Dictionary = Database.stations[station_id]
		var count := GameState.animal_count(station_id)
		var capacity := maxi(1, GameState.animal_capacity(station_id))
		var caption := "%s · %d/%d animais" % [data.name, count, capacity]
		if count >= capacity:
			caption = "%s cheio · %d/%d" % [data.name, count, capacity]
		ShopV2.label(body, caption, Rect2(ShopV2.SIDE, 0, cw, 22), 15, "CapacityLabel", CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 1, 14)
		CookV2.progress_bar(body, Rect2(ShopV2.SIDE + 4.0, 24, cw - 8.0, BAR_H), float(count) / capacity, "CapacityBar")
		var upgrade_id := _expansion(station_id)
		var plank_h := ShopV2.PAD_Y * 2.0 + ShopV2.BTN_H + (ShopV2.BTN_H + 8.0 if upgrade_id != "" else 0.0)
		var top := 24.0 + BAR_H + 8.0
		var rect := Rect2(ShopV2.SIDE, top, cw, ShopV2.list_bottom(body, plank_h) - top)
		_grid(body, station_id, model, rect)
		_footer(body, station_id, upgrade_id, ShopV2.plank_rect(body, cw, plank_h)))
	ShopV2.mount(live, "AnimalShopScreen", "Comprar animais")
	return live


static func _grid(body: Control, station_id: String, model: Dictionary, rect: Rect2) -> void:
	var ids := animal_ids(station_id)
	var list := ShopV2.lane(body, rect, CARD_H + GAP, "Animal", model)
	var grid_w := ShopV2.lane_width(rect.size.x)
	var card_w := floorf((grid_w - GAP) / 2.0)
	var rows := ceili(ids.size() / 2.0)
	var height := rows * CARD_H + maxi(0, rows - 1) * GAP
	var grid := ShopV2.plain(list.content, "AnimalGrid", Rect2(4, 4, grid_w, height))
	var factor := figure_scale(station_id)
	for index in ids.size():
		var pos := Vector2((index % 2) * (card_w + GAP), (index / 2) * (CARD_H + GAP))
		_card(grid, station_id, ids[index], Rect2(pos, Vector2(card_w, CARD_H)), factor)
	ShopV2.finish_lane(list, height + 8.0, model)


## Cartão do animal: disco com o bicho, selo "×N", nome (até 2 linhas) e o preço (ou o que falta). O cartão todo é o botão.
static func _card(grid: Control, station_id: String, id: String, rect: Rect2, factor: float) -> void:
	var animal: Dictionary = Database.animals[id]
	var error := GameState.buy_animal_error(id)
	var price := GameState.animal_price(id)
	var action: Callable
	if error == "":
		action = func() -> void:
			var reason := GameState.buy_animal(id)
			if reason != "":
				Events.toast_requested.emit(reason)
			else:
				Haptics.success()
	else:
		action = func() -> void: _explain(station_id, animal, error)
	var button := ShopV2.tap(grid, ("Buy_" if error == "" else "Locked_Buy_") + id, rect, action, true)
	if error != "":
		button.set_meta("reason", error)
	var face := button.get_node("Face") as Control
	face.name = "AnimalCard_" + id
	var w := rect.size.x
	ShopV2.card_art(face, Rect2(Vector2.ZERO, rect.size), false, error != "")
	# Disco bege com o animal (pixel: nearest, escala inteira quando cabe), centrado no cartão.
	var disc := Panel.new()
	disc.name = "Disc"
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = DISC_BG
	style.border_color = DISC_EDGE
	style.set_border_width_all(2)
	style.set_corner_radius_all(int(DISC / 2.0))
	disc.add_theme_stylebox_override("panel", style)
	disc.position = Vector2((w - DISC) / 2.0, 10.0)
	disc.size = Vector2(DISC, DISC)
	face.add_child(disc)
	disc.add_child(_figure(load(str(animal.sprite)) as Texture2D, error != "", factor))
	var owned := int(GameState.animals.get(id, 0))
	if owned > 0:
		ShopV2.pill(face, Rect2(disc.position.x + DISC - 26.0, disc.position.y + DISC - 18.0, 32, 22), "gold", "×%d" % owned, 13, "Owned")
	ShopV2.label(face, str(animal.name), Rect2(6, 80, w - 12.0, 38), 14, "AnimalName", CookV2.INK if error == "" else CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 2, 14)
	var pill_rect := Rect2(8, CARD_H - 34.0, w - 16.0, 28)
	if error == "":
		ShopV2.total_pill(face, pill_rect, price, "PricePill")
	else:
		_lock_pill(face, animal, error, price, pill_rect)


static func _figure(texture: Texture2D, dim: bool, factor: float) -> Control:
	var picture := TextureRect.new()
	picture.name = "Figure"
	picture.texture = texture
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if is_equal_approx(factor, roundf(factor)) else CanvasItem.TEXTURE_FILTER_LINEAR
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	var used := opaque_rect(texture)
	var center := Vector2(used.position) + Vector2(used.size) / 2.0
	picture.size = Vector2(texture.get_size()) * factor
	picture.position = (Vector2(DISC, DISC) / 2.0 - center * factor).round()
	picture.modulate.a = 0.75 if dim else 1.0
	return picture


## Bloqueado: cadeado + o que falta (produto n/m, o preço que ainda não dá para pagar, ou o motivo curto).
static func _lock_pill(face: Control, animal: Dictionary, error: String, price: int, rect: Rect2) -> void:
	var holder := ShopV2.plain(face, "LockPill", rect)
	CookV2.box(holder, "pill_neutral", Rect2(Vector2.ZERO, rect.size), 38, rect.size.y / 77.0, "Art")
	ShopV2.lock_icon(holder, Vector2(14, rect.size.y / 2.0), 16.0)
	var x := 26.0
	var produced: Dictionary = animal.get("requirements", {}).get("produced", {})
	for item_id: String in produced:
		var done := GameState.progress.stat("produce:" + item_id)
		if done < int(produced[item_id]):
			CookV2.item(holder, item_id, Vector2(x + 10.0, rect.size.y / 2.0), 20.0, "MissingIcon")
			ShopV2.label(holder, "%d/%d" % [done, int(produced[item_id])], Rect2(x + 22.0, 0, rect.size.x - x - 26.0, rect.size.y), 13, "LockText", CookV2.INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 12)
			return
	if error == "Faltam moedas":
		ShopV2.coin(holder, Vector2(x + 9.0, rect.size.y / 2.0), 18.0)
		ShopV2.label(holder, str(price), Rect2(x + 22.0, 0, rect.size.x - x - 26.0, rect.size.y), 14, "LockText", CookV2.INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 12)
		return
	var short := str({"Abrigo cheio": "Cheio", "Compre o abrigo primeiro": "Sem abrigo"}.get(error, error))
	ShopV2.label(holder, short, Rect2(x, 0, rect.size.x - x - 4.0, rect.size.y), 13, "LockText", CookV2.INK, HORIZONTAL_ALIGNMENT_LEFT, 2, 12)


## Tábua fixa: "Ver meus animais" (amarelo) e, com o abrigo cheio, "Ampliar" logo acima.
static func _footer(body: Control, station_id: String, upgrade_id: String, rect: Rect2) -> void:
	var plank := ShopV2.plank(body, rect, "AnimalBoard")
	var bw := minf(rect.size.x - ShopV2.PAD_X * 2.0, 220.0)
	var y := ShopV2.PAD_Y
	if upgrade_id != "":
		var data: Dictionary = Database.progression.upgrades[upgrade_id]
		var button := ShopV2.yellow(plank, "AnimalExpand", "Ampliar · %d" % int(data.get("cost", 0)), Rect2((rect.size.x - bw) / 2.0, y, bw, ShopV2.BTN_H), func() -> void:
			Events.sheet_requested.emit(str(data.name), ProgressionUi.purchase(upgrade_id)))
		button.set_meta("upgrade", upgrade_id)
		y += ShopV2.BTN_H + 8.0
	var view := ShopV2.yellow(plank, "ViewAnimals", "Ver meus animais", Rect2((rect.size.x - bw) / 2.0, y, bw, ShopV2.BTN_H), func() -> void:
		Events.sheet_requested.emit(Database.stations[station_id].name, SheetBuilder.station_view(station_id)))
	view.set_meta("caption", "Ver meus animais")
