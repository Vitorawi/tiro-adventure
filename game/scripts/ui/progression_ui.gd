class_name ProgressionUi
extends RefCounted
## Painéis da progressão, abertos pelos lugares dos mundos (Places) e pelas Missões:
## personagem (missões), construir por mundo, vender, encomendas, rotas, atributos e coleção.
## Conteúdo, requisitos e recompensas vêm dos JSON; ações passam pelo GameState.


# --- Personagens e missões ------------------------------------------------------

static func npc_portrait(npc_id: String) -> Texture2D:
	var npc: Dictionary = Database.npcs.get(npc_id, {})
	if npc.get("portrait", "") != "" and ResourceLoader.exists(npc.portrait):
		return load(npc.portrait)
	return UiKit.ui_icon(npc.get("icon", "xp"))


## Rosto grande + fala do passo atual (ou o cumprimento); o nome já está no título do painel.
## `wood`: retrato na moldura de madeira e fala em balão de papel (conversa em madeira ilustrada).
static func npc_header(box: VBoxContainer, npc_id: String, speech: String = "", animated: bool = false, wood: bool = false, portrait_size: float = 96.0) -> Label:
	var npc: Dictionary = Database.npcs.get(npc_id, {})
	var row := UiKit.hbox(4)
	var picture: Control
	if animated and npc.has("portrait_animations"):
		var portrait := NpcPortrait.new()
		portrait.name = "NpcPortrait"
		portrait.npc_id = npc_id
		portrait.custom_minimum_size = Vector2.ONE * portrait_size
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture = portrait
	else:
		picture = UiKit.icon(npc_portrait(npc_id), portrait_size)
		picture.name = "NpcPortrait"
	if wood:
		picture = StepCardUi.portrait_frame(picture as TextureRect, portrait_size + 8.0, "NpcPortrait")
	picture.size_flags_vertical = Control.SIZE_SHRINK_END  # o retrato fica embaixo e o balão aponta para ele
	row.add_child(picture)
	var balloon := SpeechBubble.new(speech if speech != "" else str(npc.get("greeting", "")), "", false, wood)
	balloon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(balloon)
	box.add_child(row)
	return balloon.label


static func quest_card(box: VBoxContainer, id: String) -> void:
	var quest: Dictionary = Database.quests[id]
	var card := UiKit.card(box, &"ReadyCardPanel" if GameState.quest_error(id) == "" else &"CardPanel")
	card.add_child(UiKit.label(quest.name, &"StrongLabel"))
	for goal: Dictionary in quest.goals:
		card.add_child(goal_row(goal, GameState.goal_value(goal)))
	card.add_child(reward_chips(quest.rewards))
	quest_action(card, id)


# --- Construir --------------------------------------------------------------------

## O pedido de compra de uma construção: com a casca do jogo, a `Sheet` o troca pelo balão no lugar (`BuyBalloon`, pela meta
## `purchase`); sem ela (teste isolado) vale o cartão de madeira.
static func purchase(id: String) -> Control:
	var unlock: Dictionary = Database.progression.upgrades[id].get("nature_unlock", {})
	if not unlock.is_empty():
		return NatureUi.panel(str(unlock.site))
	var panel := SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void: upgrade_card(box, id, true))
	panel.set_meta("purchase", id)
	panel.set_meta("sheet_wood", true)
	panel.set_meta("sheet_fit_content", true)
	return panel


## `wood`: cartão de papel no visual "madeira ilustrada" (só a folha de compra; os cartões embutidos em outros painéis ficam lisos).
static func upgrade_card(box: VBoxContainer, id: String, wood: bool = false) -> void:
	var data: Dictionary = Database.progression.upgrades[id]
	if data.has("nature_unlock"):
		box.add_child(NatureUi.levels_panel(str(data.nature_unlock.site)))
		return
	if wood:
		_wood_upgrade_card(box, id, data)
		return
	var card := UiKit.card(box)
	var hero := UiKit.disc(UiKit.ui_icon(str(data.get("icon", ""))), 96, 64)
	hero.name = "UpgradeHero"
	hero.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add_child(hero)
	card.add_child(UiKit.label(str(data.name), &"StrongLabel"))
	_text(card, data.description)
	if GameState.has_upgrade(id):
		_text(card, "Adquirido!", true)
		var place := Database.place_with_panel("station:" + id)
		if place[0] != "": card.add_child(UiKit.soft("Abrir " + str(Database.stations[id].name), Places.open.bind(place[0], place[1])))
		return
	var lock := GameState.requirement_error(data.get("requirements", {}))
	var space := GameState.storage_upgrade_preview(id)
	if not space.is_empty():
		var gain := UiKit.chip(UiKit.ui_icon(str(data.get("icon", ""))), "%d → %d" % [int(space.from), int(space.to)], null, "neutral")
		gain.name = "SpaceChip"
		card.add_child(gain)
	var materials := UiKit.flow(8)
	for item: String in data.get("materials", {}):
		materials.add_child(item_chip(item, int(data.materials[item]), true))
	if materials.get_child_count() > 0: card.add_child(materials)
	else: materials.free()
	if lock != "":
		card.add_child(UiKit.lock_hint(lock, TaskHelp.open.bind("upgrade", id)))
		return
	var reason := GameState.upgrade_error(id)
	if reason != "":
		var missing: Texture2D = UiKit.ui_icon("coin")
		var message := "Faltam %d" % maxi(0, int(data.cost) - GameState.coins)
		if GameState.coins >= int(data.cost):
			message = reason
			for item: String in data.get("materials", {}):
				if GameState.inventory.count(item) < int(data.materials[item]):
					missing = Database.item_icon(item)
					break
		card.add_child(UiKit.lock_hint(message, TaskHelp.open.bind("upgrade", id), missing))
		return
	var buy := UiKit.primary("Construir · %d" % int(data.cost) if int(data.cost) > 0 else "Construir", func() -> void:
		var error := GameState.buy_upgrade(id)
		if error == "": Events.sheet_close_requested.emit()
		else: Events.toast_requested.emit(error), UiKit.ui_icon("coin") if int(data.cost) > 0 else null)
	buy.name = "BuildUpgrade"
	card.add_child(buy)


## Cabeça comum das compras em madeira (construção e terreno): herói no quadradinho bege com brilhos, nome e descrição.
## Devolve o cartão interno para o chamador acrescentar chips, bloqueio e o botão. Nomes: `UpgradeHero`, `UpgradeName`, `UpgradeText`.
static func _wood_hero(box: VBoxContainer, icon: Texture2D, name_text: String, text: String) -> VBoxContainer:
	var inner := StepCardUi.inner_card(box, "UpgradeCard", Vector4i(16, 14, 16, 16))
	inner.add_theme_constant_override("separation", 10)
	var stage := Control.new()
	stage.name = "UpgradeStage"
	stage.custom_minimum_size = Vector2(0, 116)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(stage)
	# Tudo desenhado na razão da imagem de origem (o quadradinho é 112x119; os brilhos 66x78 e 42x46).
	var tile_h := 104.0 * 119.0 / 112.0
	var hero := MissionUi.tile(icon, "", "UpgradeHero", Vector2(104, tile_h))
	stage.add_child(hero)
	hero.set_anchors_preset(Control.PRESET_CENTER)
	hero.offset_left = -52.0
	hero.offset_right = 52.0
	hero.offset_top = -tile_h / 2.0
	hero.offset_bottom = tile_h / 2.0
	var big := StepCardUi.pic("sparkle", Vector2(26, 26.0 * 78.0 / 66.0), "UpgradeSparkle")
	stage.add_child(big)
	big.set_anchors_preset(Control.PRESET_CENTER)
	big.offset_left = 42.0
	big.offset_right = 68.0
	big.offset_top = -62.0
	big.offset_bottom = -62.0 + big.custom_minimum_size.y
	var small := StepCardUi.pic("sparkle_small", Vector2(15, 15.0 * 46.0 / 42.0), "UpgradeSparkleSmall")
	stage.add_child(small)
	small.set_anchors_preset(Control.PRESET_CENTER)
	small.offset_left = -68.0
	small.offset_right = -53.0
	small.offset_top = 22.0
	small.offset_bottom = 22.0 + small.custom_minimum_size.y
	var title := StepCardUi.wood(name_text, 22)
	title.name = "UpgradeName"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = 100.0
	inner.add_child(title)
	var description := StepCardUi.wood(text, 15, Color(Palette.WOOD_INK, 0.85))
	description.name = "UpgradeText"
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.x = 100.0
	inner.add_child(description)
	return inner


## Compra em madeira: herói grande no quadradinho bege com brilhos, nome, descrição, ganho de espaço e materiais em
## pílulas de madeira, bloqueio com cadeado e o botão verde "Construir" (ou o medalhão de "Adquirido!").
## Nomes mantidos: `UpgradeHero`, `SpaceChip`, `LockHint`, `BuildUpgrade`.
static func _wood_upgrade_card(box: VBoxContainer, id: String, data: Dictionary) -> void:
	var inner := _wood_hero(box, UiKit.ui_icon(str(data.get("icon", ""))), str(data.name), str(data.description))
	if GameState.has_upgrade(id):
		var done := UiKit.hbox(8)
		done.alignment = BoxContainer.ALIGNMENT_CENTER
		done.mouse_filter = Control.MOUSE_FILTER_IGNORE
		done.add_child(StepCardUi.done_medal(32.0, "UpgradeDone"))
		var owned := StepCardUi.wood("Adquirido!", 20, Palette.GO_INK)
		owned.name = "UpgradeOwned"
		done.add_child(owned)
		inner.add_child(done)
		var place := Database.place_with_panel("station:" + id)
		if place[0] != "":
			inner.add_child(StepCardUi.go_button("Abrir " + str(Database.stations[id].name), Places.open.bind(place[0], place[1])))
		return
	var lock := GameState.requirement_error(data.get("requirements", {}))
	var space := GameState.storage_upgrade_preview(id)
	var chips := HFlowContainer.new()
	chips.alignment = FlowContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("h_separation", 8)
	chips.add_theme_constant_override("v_separation", 6)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not space.is_empty():
		chips.add_child(StepCardUi.wood_chip(UiKit.ui_icon(str(data.get("icon", ""))), "%d → %d" % [int(space.from), int(space.to)], "", Callable(), "SpaceChip"))
	for item: String in data.get("materials", {}):
		var need := int(data.materials[item])
		var have := GameState.inventory.count(item)
		chips.add_child(StepCardUi.wood_chip(Database.item_icon(item), "%d/%d" % [have, need], "have" if have >= need else "missing", TaskHelp.open.bind("item", item, need)))
	if chips.get_child_count() > 0:
		inner.add_child(chips)
	else:
		chips.free()
	if lock != "":
		inner.add_child(StepCardUi.lock_note(lock, TaskHelp.open.bind("upgrade", id)))
		return
	var reason := GameState.upgrade_error(id)
	if reason != "":
		var missing: Texture2D = UiKit.ui_icon("coin")
		var message := "Faltam %d" % maxi(0, int(data.cost) - GameState.coins)
		if GameState.coins >= int(data.cost):
			message = reason
			for item: String in data.get("materials", {}):
				if GameState.inventory.count(item) < int(data.materials[item]):
					missing = Database.item_icon(item)
					break
		inner.add_child(StepCardUi.lock_note(message, TaskHelp.open.bind("upgrade", id), missing))
		return
	var cost := int(data.cost)
	var verb := str(data.get("verb", "Construir"))  # presente grátis (caminha, fogão da vovó) diz "Colocar"
	var buy := StepCardUi.go_button("%s · %d" % [verb, cost] if cost > 0 else verb, func() -> void:
		var error := GameState.buy_upgrade(id)
		if error == "": Events.sheet_close_requested.emit()
		else: Events.toast_requested.emit(error), StepCardUi.tex("coin") if cost > 0 else null)
	buy.name = "BuildUpgrade"
	inner.add_child(buy)


# --- Vila: vender e encomendas --------------------------------------------------------

## Acessos antigos continuam válidos; cada lugar abre só sua função.
static func market_panel(tab: String = "sell", world_id: String = "village") -> Control:
	return MarketUi.orders() if tab == "orders" else MarketUi.sell(world_id)

static func sell_panel() -> Control:
	return MarketUi.sell()

static func orders_panel(focus: String = "") -> Control:
	return MarketUi.orders(focus)


# --- Rotas (passeios, mina, pomar) ------------------------------------------------------

## Rotas de um ou mais grupos ("orchard"...). Só uma por vez em todo o jogo. Madeira ilustrada: o espaço com a rota
## em andamento em cima (faixa de madeira), as rotas para escolher embaixo.
static func routes_panel(place: String, focus: String = "") -> Control:
	var groups := place.split("+")
	return ProjectUi.wood_sheet(SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		box.add_theme_constant_override("separation", 10)
		var activity: Dictionary = GameState.progress.activity
		var remaining := GameState.activity_remaining() if not activity.is_empty() else 0
		var running_data: Dictionary = {}
		var slot: Control
		if activity.is_empty():
			slot = StationWood.Slot.new("empty")
		else:
			var running: Dictionary = Database.progression.activities.get(activity.id, {})
			running_data = running
			var duration := maxf(1.0, float(activity.ready_at) - float(activity.started_at))
			var running_item := str(running.get("rewards", {}).get("items", {}).keys()[0]) if not running.get("rewards", {}).get("items", {}).is_empty() else ""
			var icon := Database.item_icon(running_item) if running_item != "" else UiKit.ui_icon(str(running.get("icon", "")))
			slot = StationWood.Slot.new("ready" if remaining == 0 else "busy", running_item, icon, 1.0 - remaining / duration, "" if remaining == 0 else TimeText.short(remaining))
		var strip := UiKit.hbox(10)
		strip.alignment = BoxContainer.ALIGNMENT_CENTER
		strip.add_child(slot)
		if not activity.is_empty() and remaining == 0:
			var collect := StepCardUi.go_button("Pegar", func() -> void:
				var error := GameState.collect_activity()
				if error != "":
					Events.toast_requested.emit(error)
				else:
					Events.items_gained.emit(running_data.get("rewards", {}).get("items", {}), int(running_data.get("rewards", {}).get("coins", 0)), Vector2(-1.0, -1.0)))
			collect.name = "CollectRoute"
			collect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			collect.custom_minimum_size.x = 120.0
			strip.add_child(collect)
		box.add_child(StationWood.tray_strip(strip, "RouteSlot"))
		var heading := StepCardUi.wood("Rotas", 18)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(heading)
		for id: String in Database.progression.activities:
			var data: Dictionary = Database.progression.activities[id]
			if not str(data.get("place", "walk")) in groups or (focus != "" and id != focus):
				continue
			var chips: Array[Control] = [StepCardUi.wood_chip(UiKit.ctl_icon("clock"), TimeText.short(int(data.seconds)))]
			for item: String in data.rewards.get("items", {}):
				chips.append(StepCardUi.wood_chip(Database.item_icon(item), "+%d" % int(data.rewards.items[item]), "have"))
			if int(data.rewards.get("coins", 0)) > 0:
				chips.append(StepCardUi.wood_chip(UiKit.ui_icon("coin"), "+%d" % int(data.rewards.coins), "have"))
			var reason := GameState.activity_error(id)
			var go := WelcomeSheet._button("Começar", false, 96.0, "StartRoute_" + id, func() -> void:
				var error := GameState.start_activity(id)
				if error != "":
					Events.toast_requested.emit(error))
			var line := ProjectUi.row("Route_" + id, UiKit.ui_icon(data.get("icon", "")), str(data.name), chips, go if reason == "" else null, Callable(), reason != "")
			box.add_child(line)
			if reason != "":
				go.free()
				box.add_child(StepCardUi.lock_note(reason, TaskHelp.open.bind("route", id)))
	))


# --- Passeios -------------------------------------------------------------------------

## Painel do portão da Praça: a caixa de passeios (`WalkBox`).
static func walks_panel() -> Control:
	var box := WalksUi.build()
	box.name = "WalksPanel"
	return box


## Materiais do passeio (trail) que aparecem na primeira volta ou na tabela, sem repetir.
static func walk_materials(id: String) -> Array[String]:
	var result: Array[String] = []
	var loot: Dictionary = GameState.walk_def(id).get("loot", {})
	var pools: Array = [loot.get("first", {})]
	pools.append_array(loot.get("table", []))
	for pool: Dictionary in pools:
		for item: String in pool.get("items", {}):
			if Database.items.get(item, {}).get("category", "") == "trail" and not item in result:
				result.append(item)
	return result


static func _center(control: Control) -> Control:
	if control is Label:
		(control as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		control.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return control


# --- Atributos e coleção --------------------------------------------------------------

static func _next_milestone(skill_id: String, current: int) -> Dictionary:
	var best := {}
	for kind: String in ["activity", "crop", "recipe"]:
		var group: Dictionary = {"activity": Database.progression.activities, "crop": Database.crops, "recipe": Database.recipes}[kind]
		for content_id: String in group:
			var entry: Dictionary = group[content_id]
			var required := int(entry.get("requirements", {}).get("skills", {}).get(skill_id, 0))
			if required <= current or (not best.is_empty() and required >= int(best.level)):
				continue
			match kind:
				"activity":
					best = {"level": required, "icon": UiKit.ui_icon(entry.get("icon", "action_play")), "name": entry.name}
				"crop":
					best = {"level": required, "icon": Database.item_icon(content_id), "name": Database.item_name(content_id)}
				"recipe":
					best = {"level": required, "icon": Database.item_icon(Database.recipe_output(entry)), "name": Database.item_name(Database.recipe_output(entry))}
	return best


static var _collection_tab := "clothes"


static func collection_panel() -> Control:
	return ProjectUi.wood_sheet(SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		box.add_theme_constant_override("separation", 10)
		var entries: Array[Dictionary] = [{"id": "clothes", "text": "Roupas"}]
		for entry: Dictionary in [{"id": "finds", "text": "Achados"}, {"id": "friends", "text": "Amigos"}]:
			if GameState.progress.feature_unlocked(entry.id): entries.append(entry)
		if not entries.any(func(entry: Dictionary) -> bool: return entry.id == _collection_tab): _collection_tab = "clothes"
		var tabs := MissionUi.tabs(entries, _collection_tab, func(id: String) -> void:
			_collection_tab = id
			(box as SheetBuilder.LiveBox).refresh())
		box.add_child(tabs)
		match _collection_tab:
			"friends": box.add_child(FriendUi.album())
			"finds": box.add_child(FindUi.album())
			_: box.add_child(_clothes_panel())
	))


static func _clothes_panel() -> Control:
	return SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		box.add_theme_constant_override("separation", 10)
		var count := 0
		var total := 0
		var grid := GridContainer.new()
		grid.name = "ClothesGrid"
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		for id: String in Database.collections:
			var data: Dictionary = Database.collections[id]
			var earned := GameState.progress.collection.has(id)
			if not GameState.has_overlay(id): continue
			if str(data.get("source", "")).begins_with("friend:") and not earned and not GameState.progress.feature_unlocked("friends"): continue
			if data.get("rarity", "") == "legendary" and not earned and not GameState.progress.feature_unlocked("legendary_walks"): continue
			total += 1
			count += 1 if earned else 0
			var wearing := earned and str(GameState.progress.equipped.get(str(data.slot), "")) == id
			var tile := CodexUi.tile({
				"name": "Equip_" + id, "icon": UiKit.ui_icon(data.icon), "caption": str(data.name) if earned else "?",
				"dim": not earned, "mark": "check" if wearing else ("lock" if not earned else ""),
				"tooltip": "Raro de passeio" if not earned and (str(data.get("source", "")).begins_with("walk:") or str(data.get("source", "")).begins_with("legendary:")) else "",
				"on_tap": func() -> void:
					if not earned:
						Events.sheet_requested.emit(str(data.name), _clothing_source(id))
						return
					var on_now := str(GameState.progress.equipped.get(str(data.slot), "")) == id
					var error := GameState.unequip(str(data.slot)) if on_now else GameState.equip(id)
					if error != "": Events.toast_requested.emit(error),
			}, 92.0, 112.0)
			if not earned:
				var picture := tile.get_node_or_null("Picture") as CanvasItem
				if picture != null:
					picture.modulate = Color(0, 0, 0, 0.45)
				var lock := tile.get_node_or_null("ClothingLock") as Control
				if lock != null and (str(data.get("source", "")).begins_with("walk:") or str(data.get("source", "")).begins_with("legendary:")):
					lock.name = "RareHint_" + id
			grid.add_child(tile)
		var progress := StepCardUi.wood_chip(null, "%d/%d" % [count, total])
		progress.name = "CollectionProgress"
		progress.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(progress)
		box.add_child(grid)
	)


## Origem fica no detalhe para manter os quadrados compactos (folha de madeira com o ícone e a ação calma).
static func _clothing_source(id: String) -> Control:
	var box := UiKit.vbox(10)
	ProjectUi.wood_sheet(box)
	var data: Dictionary = Database.collections[id]
	var inner := StepCardUi.inner_card(box, "ClothingSource")
	inner.add_theme_constant_override("separation", 10)
	var plate := HelpUi._plate(UiKit.ui_icon(data.icon), "", 76.0, 64.0, "ClothingPicture")
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	inner.add_child(plate)
	inner.add_child(StepCardUi.lock_note("Você ainda não tem"))
	var source := str(data.get("source", ""))
	var note := ""
	var go_name := ""
	var go_target: Dictionary = {}
	if source.begins_with("walk:") or source.begins_with("legendary:"):
		note = "Lendário de passeio" if source.begins_with("legendary:") else "Raro de passeio: " + str(GameState.walk_def(source.trim_prefix("walk:")).get("name", ""))
		go_name = "Ir"
		go_target = {"world": "park", "place": "walk"}
	elif source == "friends":
		note = "Os seis amigos no 3º coração"
		go_name = "Ir"
		go_target = {"world": "park", "place": "friends"}
	elif source.begins_with("friend:"):
		var friend_id := source.trim_prefix("friend:")
		note = str(GameState.friend_def(friend_id).name) + " ♥3"
		go_name = "Ir"
		go_target = {"world": "park", "place": "friend:" + friend_id}
	elif data.has("recipe"):
		go_name = "Costura"
		go_target = {"world": "park", "place": "sewing"}
	elif data.get("shop", "") == "petshop":
		go_name = "Pet shop"
		go_target = {"world": "park", "place": "petshop"}
	if note != "":
		var label := StepCardUi.wood(note, 15, Color(Palette.WOOD_INK, 0.85))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		inner.add_child(label)
	if go_name != "":
		inner.add_child(WelcomeSheet._button(go_name, false, 160.0, "SourceGo", Places.go.bind(go_target)))
	return box


# --- Peças ------------------------------------------------------------------------------

static func rewards_text(rewards: Dictionary) -> String:
	var parts: PackedStringArray = []
	if int(rewards.get("coins", 0)) > 0:
		parts.append("%d moedas" % int(rewards.coins))
	if not rewards.get("items", {}).is_empty():
		parts.append(Database.describe_amounts(rewards["items"]))
	for id: String in rewards.get("collections", []):
		parts.append(Database.collections.get(id, {}).get("name", id))
	return " · ".join(parts)


## Linha de título de cartão: ícone (UiKit.ui_icon) + nome.
static func _title(card: VBoxContainer, icon_name: String, text: String) -> void:
	var row := UiKit.hbox()
	var texture := UiKit.ui_icon(icon_name) if icon_name != "" else null
	if texture:
		row.add_child(UiKit.icon(texture, 32))
	var title := UiKit.label(text, &"StrongLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	card.add_child(row)


static func _text(box: VBoxContainer, text: String, small: bool = false) -> void:
	if text != "":
		box.add_child(UiKit.label(text, &"SmallLabel" if small else &""))


## Botão de ação do GameState; toast com o resultado. Bloqueado: motivo curto embaixo e,
## se houver `help`, um "?" ao lado que abre o "Como fazer".
## `primary` = botão principal do painel; em listas de cartões repetidos use `false` (secundário pequeno).
static func _action(box: VBoxContainer, text: String, action: Callable, reason: String = "", done: String = "", help: Callable = Callable(), primary: bool = true) -> void:
	if reason != "":
		box.add_child(UiKit.lock_hint(reason, help if help.is_valid() else TaskHelp.open.bind("stat", "growth")))
		return
	var on_press := func() -> void:
		var error: String = action.call()
		if error != "" or done != "":
			Events.toast_requested.emit(error if error != "" else done)
	var button := UiKit.primary(text, on_press) if primary else UiKit.soft(text, on_press, null, true)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := UiKit.hbox(8)
	row.add_child(button)
	box.add_child(row)


## Chips "tem/precisa" com ícone de cada item (verde = suficiente).
static func _amounts(card: VBoxContainer, amounts: Dictionary) -> void:
	if amounts.is_empty():
		return
	var row := UiKit.flow()
	for id: String in amounts:
		var have := GameState.inventory.count(id)
		var need := int(amounts[id])
		row.add_child(item_chip(id, need))
	card.add_child(row)


## [Ir | Receber] + "?". O Ir leva ao lugar da missão; o "?" explica o que falta.
static func quest_action(box: VBoxContainer, id: String, primary: bool = true) -> void:
	var ready := GameState.quest_error(id) == ""
	var shortage := GameState.quest_reward_shortage(id)
	var row := UiKit.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(UiKit.ctl_button("help", TaskHelp.open.bind("quest", id), 32, "sunken"))
	var action := func() -> void:
		if not shortage.is_empty(): Places.go({"storage": str(shortage.depot)})
		elif ready: claim_quest_fx(id, box.get_global_rect().get_center())
		else: Places.go(quest_go_target(id))
	var button := UiKit.small_go("Pegar" if ready else "Ir →", action) if primary or ready else UiKit.soft("Ir →", action, null, true)
	button.name = "ClaimQuest_" + id if ready else "QuestGo_" + id
	if not shortage.is_empty():
		button.free()
		button = UiKit.soft("Liberar espaço", action, UiKit.ui_icon(str(Database.progression.storage.get(str(shortage.depot), {}).get("icon", "tab_bag"))), true)
		button.name = "QuestSpace_" + id
	row.add_child(button)
	box.add_child(row)


## Toda entrega de missão usa o motor uma vez; o sinal só apresenta o prêmio já recebido.
static func claim_quest_fx(id: String, origin: Vector2) -> String:
	var rewards: Dictionary = Database.quests.get(id, {}).get("rewards", {}).duplicate(true)
	var error := GameState.claim_quest(id)
	if error == "": Events.items_gained.emit(rewards.get("items", {}), int(rewards.get("coins", 0)), origin)
	else: Events.notice_requested.emit("error", error, "")
	return error


static func quest_speech(id: String, inside: bool = false) -> HBoxContainer:
	var quest: Dictionary = Database.quests[id]
	var row := UiKit.hbox(8)
	row.add_child(UiKit.disc(npc_portrait(str(quest.get("npc", ""))), 56, 56))
	var bubble := SpeechBubble.new(str(quest.get("dialogue", "")), "", inside)
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(bubble)
	return row


## Mesmo próximo destino na folha e na festa de capítulo, sem estado persistente.
static func next_step_card(id: String) -> Control:
	var holder := UiKit.vbox(0)
	holder.name = "NextStepCard"
	holder.set_meta("quest", id)
	var card := UiKit.card(holder)
	var goal := current_goal(id)
	var target := Places.quest_target(id)
	var row := UiKit.hbox(8)
	row.add_child(UiKit.disc(goal_icon(goal), 44, 40))
	var info := UiKit.vbox(4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UiKit.fill_label(str(Database.quests[id].name)))
	var destination := UiKit.label(quest_place_name(target), &"SmallLabel", Palette.INK_SOFT)
	destination.name = "QuestDestination"
	info.add_child(destination)
	row.add_child(info)
	row.add_child(UiKit.short_label("%d/%d" % [mini(GameState.goal_value(goal), int(goal.get("target", 1))), int(goal.get("target", 1))], &"SmallLabel"))
	card.add_child(row)
	return holder


static func quest_place_name(target: Dictionary) -> String:
	if target.has("farewell"): return "Almoço de despedida"
	if target.has("intro"): return "História"
	if target.has("growth") or target.get("screen", "") == "pet" or target.has("care"): return "Tiro"
	if target.get("screen", "") == "bag" or target.has("storage"): return "Mochila"
	if target.has("notebook"): return "Álbum" if str(target.notebook) == "album" else "Caderninho"
	# Passear junto não guarda o mundo no `go`: sem isto o destino caía na Casa (o padrão).
	if target.has("leash"):
		if str(target.leash) == "training": return str(Database.worlds.get("park", {}).get("name", "Praça"))
		return str(Database.worlds.get(str(Database.place_with_panel("walks")[0]), {}).get("name", "Praça"))
	var world: Dictionary = Database.worlds.get(str(target.get("world", "house")), {})
	var spot := str(target.get("spot", target.get("place", ""))).trim_prefix("place:")
	if spot.begins_with("npc:"): return str(Database.npcs.get(spot.trim_prefix("npc:"), {}).get("name", ""))
	if spot.begins_with("buy:"): return str(Database.progression.upgrades.get(spot.trim_prefix("buy:"), {}).get("name", ""))
	return str(world.get("places", {}).get(spot, {}).get("name", world.get("name", "Tiro")))


## Texto do botão que leva ao próximo passo. Passear junto começa o passeio (ou o treino), não é um lugar.
static func quest_go_text(target: Dictionary) -> String:
	if target.has("leash"):
		return "Ir até a Praça" if str(target.leash) == "training" else "Ir passear"
	return "Ir para " + quest_place_name(target)


## Leva ao lugar do OBJETIVO da missão (ex.: ensopado → fogão), sem pular para o ingrediente
## que falta; a cadeia de passos fica no "?" (TaskHelp).
static func quest_go_target(id: String) -> Dictionary:
	return Places.quest_target(id)


## Objetivo que falta (ou o primeiro, se todos cumpridos).
static func current_goal(id: String) -> Dictionary:
	var goals: Array = Database.quests[id].goals
	for goal: Dictionary in goals:
		if GameState.goal_value(goal) < int(goal.get("target", 1)):
			return goal
	return goals[0]


## Rotina compacta: anel, nome/instrução, prêmio e ação. O dono da tela decide o principal.
static func routine_card(box: VBoxContainer, kind: String, id: String, primary: bool = false) -> void:
	if GameState.routine_claimed(kind, id): return
	var data := GameState.routine_data(kind, id)
	var goal: Dictionary = data.goal
	var target := GameState.routine_target(kind, id)
	var value := mini(GameState.routine_value(kind, id), target)
	var ready := GameState.routine_error(kind, id) == ""
	var action := func() -> void:
		if ready: claim_routine_rows(box, [{"kind": kind, "id": id}])
		else: Places.go(Places.goal_target({"type": "stat", "key": goal.key}))
	var button := UiKit.primary("Pegar", action) if ready and primary else UiKit.soft("Pegar" if ready else "Ir", action, null, true)
	button.custom_minimum_size = Vector2(60, 44)
	var action_column := UiKit.vbox(0)
	action_column.add_child(button)
	var panel := UiKit.list_row(null, "", [], action_column)
	panel.name = "Routine_" + kind + "_" + id
	var row := panel.get_child(0).get_child(0) as HBoxContainer
	row.add_theme_constant_override("separation", 6)
	row.get_child(0).free()
	row.get_child(0).free()
	var progress := UiKit.vbox(0)
	var ring := RingProgress.new()
	ring.custom_minimum_size = Vector2(52, 52)
	ring.texture = stat_icon(str(goal.key))
	ring.progress = float(value) / maxi(1, target)
	progress.add_child(ring)
	var number := UiKit.short_label("%d/%d" % [value, target], &"SmallLabel")
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress.add_child(number)
	row.add_child(progress)
	row.move_child(progress, 0)
	var info := UiKit.vbox(0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := UiKit.hbox(2)
	if ready:
		var badge := UiKit.badge(1)
		badge.name = "ReadyDot"
		badge.text = "!"
		title.add_child(badge)
	var name_label := UiKit.fill_label(str(data.name), &"StrongLabel")
	title.add_child(name_label)
	info.add_child(title)
	info.add_child(UiKit.label(str(data.get("description", data.name)), &"SmallLabel"))
	var prize := UiKit.hbox(2)
	prize.add_child(UiKit.icon(UiKit.ui_icon("coin"), 16))
	prize.add_child(UiKit.short_label("+%d" % int(data.get("rewards", {}).get("coins", 0)), &"SmallLabel", Palette.GO_INK))
	action_column.add_child(prize)
	row.add_child(info)
	row.move_child(info, 1)
	if ready:
		panel.ready.connect(func() -> void:
			var style := panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
			style.border_color = Palette.GO
			panel.add_theme_stylebox_override("panel", style))
	box.add_child(panel)


## Recebe somente as elegíveis; anima antes do LiveBox reconstruir e não repete prêmios.
static func claim_routine_rows(host: Control, entries: Array[Dictionary]) -> void:
	var live: Node = host
	while live and not live is SheetBuilder.LiveBox: live = live.get_parent()
	if live and bool(live.get_meta("ui_animating", false)): return
	if live: live.set_meta("ui_animating", true)
	for entry: Dictionary in entries:
		if GameState.routine_error(entry.kind, entry.id) != "": continue
		var row := host.find_child("Routine_" + str(entry.kind) + "_" + str(entry.id), true, false) as Control
		var origin := row.get_global_rect().get_center() if row else host.get_global_rect().get_center()
		var rewards: Dictionary = GameState.routine_data(entry.kind, entry.id).get("rewards", {})
		var error := GameState.claim_routine(entry.kind, entry.id)
		if error != "":
			Events.toast_requested.emit(error)
			continue
		Events.items_gained.emit(rewards.get("items", {}), int(rewards.get("coins", 0)), origin)
		if row: Motion.pop_out(row, false)
	if not is_instance_valid(host): return
	await host.get_tree().create_timer(0.0 if Motion.reduced else Motion.POP_OUT).timeout
	if is_instance_valid(live):
		live.set_meta("ui_animating", false)
		(live as SheetBuilder.LiveBox).refresh()


## História completa: capítulos passados (✓), o atual com os passos e os próximos apagados.
static func story_panel() -> Control:
	return SheetBuilder.tall(SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		var current := GameState.progress.chapter_index()
		var list := UiKit.list_card(box)
		for i in Database.progression.chapters.size():
			var chapter: Dictionary = Database.progression.chapters[i]
			var index: int = i + 1
			var row := UiKit.list_row(UiKit.ctl_icon("check" if index < current else ("chev" if index == current else "lock")), str(chapter.name), [])
			list.add_child(row)
			if index > current: row.modulate.a = 0.5
			if index == current:
				var details := UiKit.vbox(8)
				(row.get_child(0) as VBoxContainer).add_child(details)
				for id: String in GameState.progress.main_quests(index):
					var claimed := GameState.progress.claimed_quests.has(id)
					var step := UiKit.list_row(UiKit.ctl_icon("check" if claimed else "lock"), str(Database.quests[id].name), [])
					if claimed: step.modulate = Palette.INK_SOFT
					details.add_child(step)
	))

# --- Peças visuais de missão ---------------------------------------------------------------

## Ícone de um objetivo pelo tipo: item, construção, atributo, moedas ou contador.
static func goal_icon(goal: Dictionary) -> Texture2D:
	var key: String = goal.get("key", "")
	match str(goal.get("type", "stat")):
		"owned":
			return UiKit.ui_icon(Database.progression.upgrades.get(key, {}).get("icon", "tab_house"))
		"skill":
			return UiKit.ui_icon(Database.progression.skills.get(key, {}).get("icon", "xp"))
		"have", "deliver", "week_delivered":
			return Database.item_icon(key)
		"coins":
			return UiKit.ui_icon("coin")
		"chapter":
			return UiKit.ui_icon("tab_tasks")
		"quest":
			return npc_portrait(str(Database.quests.get(key, {}).get("npc", "")))
		"project":
			return UiKit.ui_icon(str(Database.project(key).get("icon", "tab_map")))
		"growth", "courage":
			return UiKit.ui_icon("tab_pet")
	return stat_icon(key)


## Ícone de um contador ("harvest", "produce:plank", "activity:lane"...).
static func stat_icon(key: String) -> Texture2D:
	if key in ["open:album", "album_tutorial"] or key.begins_with("photo_open:"): return UiKit.ui_icon("album_story")
	if key == "open:growth": return UiKit.ui_icon("tab_pet")
	var prefix := key.get_slice(":", 0)
	var arg := key.get_slice(":", 1) if ":" in key else ""
	if prefix in ["trick", "trick_learned"]:
		return UiKit.ui_icon("trick_" + (arg if arg != "" else "paw"))
	if prefix in ["friend_gift", "friend_level", "friend_met", "play_duo", "friend_hearts"]:
		return UiKit.ui_icon(str(GameState.friend_def(arg if arg != "" else "pipoca").get("icon", "heart")))
	if arg != "" and prefix in ["harvest", "produce"]:
		return Database.item_icon(arg)
	if prefix == "activity":
		return UiKit.ui_icon(Database.progression.activities.get(arg, {}).get("icon", "action_play"))
	if prefix == "talk":
		return npc_portrait(arg)
	if prefix == "open":
		return UiKit.ui_icon(Database.worlds[arg].get("icon", "tab_map") if Database.worlds.has(arg) else "tab_" + arg)
	var icons := {"feed": "need_hunger", "bathe": "action_bathe", "play": "action_play", "pet": "action_pet", "care_useful": "action_pet", "production_jobs": "item_carrot_snack", "wish": "tab_wishes", "harvest": "tab_farm", "water": "action_water", "produce": "item_carrot_snack", "trade": "coin", "sold": "coin", "orders": "item_treat_box", "order": "item_treat_box", "explore": "tab_map", "quests": "tab_tasks", "build": "item_plank",
		"calm": "action_pet", "leash_walk": "item_first_leash", "leash_training": "item_first_leash"}
	return UiKit.ui_icon(icons.get(prefix, "xp"))


## Linha de objetivo: ícone + instrução breve + barra e "3/6".
static func goal_row(goal: Dictionary, value: int, px: int = 32) -> HBoxContainer:
	var target := int(goal.get("target", 1))
	var row := UiKit.hbox(8)
	if str(goal.get("type", "")) == "courage":
		row.add_child(_courage_medal(value, px))
	else:
		row.add_child(_growth_silhouette(goal, value, px) if str(goal.get("type", "")) == "growth" else UiKit.icon(goal_icon(goal), px))
	var info := UiKit.vbox(4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UiKit.label(goal.get("label", ""), &"SmallLabel"))
	var progress := UiKit.hbox(8)
	var bar := UiKit.bar(100.0 * mini(value, target) / maxi(1, target), Palette.GO_INK, 12)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress.add_child(bar)
	progress.add_child(UiKit.short_label("%d/%d" % [mini(value, target), target], &"", Palette.GO_INK if value >= target else null))
	info.add_child(progress)
	row.add_child(info)
	return row


## Objetivo de coragem: o medalhão do degrau que o Tiro está buscando (provisório até a arte da etapa 09).
static func _courage_medal(_value: int, px: int) -> Control:
	var info := GameState.courage_info()
	var n: int = int(info.next_level) if int(info.next_level) >= 0 else int(info.level)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(px, px)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var medal := CourageUi.medal(n, px)
	medal.name = "CourageGoalMedal"
	holder.add_child(medal)
	return holder


## Objetivo de crescimento: a silhueta da fase que vem (vira o retrato quando ele já cresceu).
static func _growth_silhouette(goal: Dictionary, value: int, px: int) -> Control:
	var index: int = GameState.growth.phase_index(str(goal.key))
	if index < 0:
		return UiKit.icon(goal_icon(goal), px)
	var info := GameState.growth_info()
	var phase: Dictionary = info.phases[index]
	if value >= int(goal.get("target", 1)):
		var photo := UiKit.icon(load(DogArt.head(str(phase.id))), px)
		photo.name = "GrowthGoalPhoto"
		if not DogLook.is_illustrated(photo.texture):
			photo.material = DogLook.material()
			(photo.material as ShaderMaterial).set_shader_parameter("coat", float(phase.coat))
		return photo
	var done: int = info.requirements.size() - GrowthUi.missing(info)
	var holder := GrowthUi.silhouette(phase, done, info.ready, "GrowthGoalSilhouette", px)
	holder.custom_minimum_size.y = px
	return holder


## Recompensas em chips: [moeda] +40  [cenoura] +2  [atributo] +20  [roupa] +1.
static func reward_chips(rewards: Dictionary) -> HFlowContainer:
	var row := UiKit.flow()
	if int(rewards.get("coins", 0)) > 0:
		row.add_child(UiKit.chip(UiKit.ui_icon("coin"), "+%d" % int(rewards.coins), null, "prize"))
	for id: String in rewards.get("items", {}):
		var label := "+%d" % int(rewards.items[id])
		if Database.items.get(id, {}).get("category", "") == "keepsake":
			label += " " + Database.item_name(id)
		row.add_child(UiKit.chip(Database.item_icon(id), label, null, "prize"))
	for id: String in rewards.get("collections", []):
		if not GameState.progress.collection.has(id):
			row.add_child(UiKit.chip(UiKit.ui_icon("item_accessory_set"), "+1"))
	return row


## Ingrediente: ícone + tem/precisa (verde/vermelho); tocar mostra de onde vem.
static func item_chip(id: String, need: int, semantic: bool = false) -> Button:
	var have := GameState.inventory.count(id)
	return UiKit.tap_chip(Database.item_icon(id), "%d/%d" % [have, need], TaskHelp.open.bind("item", id, need), Palette.GO_INK if have >= need else Palette.ALERT_INK, ("have" if have >= need else "missing") if semantic else "")
