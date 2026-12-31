class_name Places
extends RefCounted
## Lugares e personagens dos mundos (data/worlds.json): abrir, listar e avisar.
##
## Um lugar tem "panel", que diz o que ele abre:
##   station:<id>            uma estação (bancada, ateliê)        inventory  geladeira/mochila
##   stations:<id>+<id>      várias estações num painel (cozinha) feed       tigela (dar comida)
##   farm                    canteiros e terrenos                 sleep      sofá (soneca)
##   sell / orders / contracts   venda / vizinhos / banca própria    travel:<mundo> viagem
##   routes:<tipo>+<tipo>    rotas ("walk", "mine", "orchard")
## "upgrade" = construção necessária (sem ela, tocar abre a compra); "upgrades" = compras feitas
## dentro do painel (ex.: picareta no portão); "requirements" = lugar fechado até cumprir;
## "hidden" = fora da lista "Lugares". Nas salas (rooms/<id>.json) objetos e zonas usam
## "action": "place:<id>", "npc:<id>" ou "market:<aba>".


## Abre um lugar do mundo (painel inferior, ação ou viagem).
static func open(world_id: String, place_id: String, from_object: bool = false) -> void:
	var place: Dictionary = Database.worlds.get(world_id, {}).get("places", {}).get(place_id, {})
	if place.is_empty():
		return
	var closed := place_error(place)
	if closed != "":
		Events.toast_requested.emit("Ainda não: " + closed)
		return
	var upgrade: String = place.get("upgrade", "")
	if upgrade != "" and not GameState.has_upgrade(upgrade):
		run(world_id, "buy:" + upgrade)
		return
	var panel: String = place.get("panel", "")
	var kind := panel.get_slice(":", 0)
	var arg := panel.get_slice(":", 1) if ":" in panel else ""
	if kind == "week_cart" and GameState.merchant_intro_due() and MissionTalk.can_open():
		open_npc("merchant")  # primeira visita: ele se apresenta e diz o que quer; depois a carroça abre os pedidos
		return
	match kind:
		"week_yard":
			YardPlay.menu()
		"trick_lesson", "trick_show":
			TrickUi.open()
		"tricks":
			TrickUi.open_nina()
		"house":
			Events.sheet_requested.emit(place.name, HouseUi.bed() if arg == "bed" else HouseUi.wall())
		"travel":
			Events.sheet_close_requested.emit()
			Events.world_requested.emit(arg, "")
		"trail":
			# Depois do primeiro passeio pela trilha, a placa vira atalho de viagem para a Natureza.
			if GameState.progress.stat("leash_walk:forest_trail") > 0 and GameState.requirement_error(Database.worlds.nature.get("requirements", {})) == "":
				Events.sheet_close_requested.emit()
				Events.world_requested.emit("nature", "")
			else:
				Events.sheet_requested.emit(place.name, WalksUi.trail_panel())
		"sleep":
			var sleeping := not GameState.dog.sleeping
			GameState.set_sleeping(sleeping)
			Events.tiro_said.emit("Hora da soneca!" if sleeping else "Acordou!")
		"petshop":
			BuyShop.open_shop("petshop")
		_:
			var content := _panel(kind, arg, world_id) if kind in ["nature", "contracts"] else _with_upgrades(_panel(kind, arg, world_id), place.get("upgrades", []))
			# Ao tocar na estação do mapa, deixa o objeto à vista; puxar a alça para cima amplia a consulta.
			if from_object and kind in ["station", "stations"]:
				content.set_meta("sheet_size", "half")
			Events.sheet_requested.emit(place.name, content)


static func place_error(place: Dictionary) -> String:
	return GameState.requirement_error(place.get("requirements", {}))


static func _panel(kind: String, arg: String, world_id: String = "village") -> Control:
	match kind:
		"week_cart":
			if GameState.recipe_book_open():
				GameState.note_recipe_hint("cart")  # antes do Livro a pista não diz nada e cobre o Entregar
			return OrdersUi.build_cart()
		"friends":
			return FriendsUi.panel()
		"community":
			return ProjectUi.community(arg if arg != "" else "park")
		"project":
			return ProjectUi.panel(arg)
		"station":
			return SheetBuilder.station_view(arg)
		"stations":
			return SheetBuilder.stations_view(arg.split("+"))
		"inventory":
			return SheetBuilder.inventory_view()
		"fridge":
			return SheetBuilder.inventory_view("fridge")
		"storage":
			return SheetBuilder.inventory_view(arg)
		"feed":
			return SheetBuilder.food_picker()
		"farm":
			return SheetBuilder.farm_view()
		"greenhouse":
			return SheetBuilder.farm_view("", true)
		"orchard":
			return SheetBuilder._wood_sheet(SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
				for item: String in Database.farm.orchard_fruit:
					box.add_child(StationTray.orchard_detail(item, Vector2(-1, -1)))))
		"market":
			return ProgressionUi.market_panel(arg, world_id)
		"sell":
			return MarketUi.sell(world_id)
		"orders":
			return MarketUi.orders()
		"contracts":
			return MarketUi.orders("", "contracts")
		"routes":
			return ProgressionUi.routes_panel(arg)
		"walks":
			return ProgressionUi.walks_panel()
		"nature":
			var site := _site_of_group(arg)
			if site != "":
				return NatureUi.panel(site)
	return UiKit.label("Em breve!")


## Local da Natureza (Bosque, Caverna, Prado) de um grupo de rotas ("walk", "creek+mine+crystal"...) ou "".
static func _site_of_group(arg: String) -> String:
	for site: String in Database.progression.nature_sites:
		if arg.get_slice("+", 0) in Database.progression.nature_sites[site].groups:
			return site
	return ""


## Local da Natureza que um lugar do mundo abre ("" se o lugar não for da Natureza).
static func nature_site(world_id: String, place_id: String) -> String:
	var panel: String = Database.worlds.get(world_id, {}).get("places", {}).get(place_id, {}).get("panel", "")
	return _site_of_group(panel.get_slice(":", 1)) if panel.begins_with("nature:") else ""


## Atalhos e Lugares usam a bandeja do mundo visível; `open` continua sendo a consulta em painel.
static func open_tray(world_id: String, place_id: String) -> bool:
	var place: Dictionary = Database.worlds.get(world_id, {}).get("places", {}).get(place_id, {})
	if place.is_empty() or place_error(place) != "":
		return false
	var upgrade: String = place.get("upgrade", "")
	if upgrade != "" and not GameState.has_upgrade(upgrade):
		return false
	var panel: String = place.get("panel", "")
	for room: Node in (Engine.get_main_loop() as SceneTree).get_nodes_in_group("room_views"):
		if not room is RoomView or room.world_id != world_id or not room.is_visible_in_tree():
			continue
		if panel == "orchard" and room.open_orchard_tray():
			return true
		if panel == "greenhouse" and room.can_open_greenhouse_tray():
			Events.sheet_close_requested.emit()
			room.open_greenhouse_tray()
			return true
		if panel == "fishing" and room.has_method("open_fishing"):
			Events.sheet_close_requested.emit()
			room.open_fishing()
			return true
		if panel == "farm":
			# O Ir geral abre as sementes direto; sem espaço, mostra a ferramenta da plantação.
			for status: String in ["empty", "ready", "growing"]:
				for index: int in room.plot_indices():
					var reserved := status == "empty" and index == int(Database.farm.corn_plot)
					if not reserved and not GameState.is_greenhouse_plot(index) and GameState.plot_status(index) == status:
						Events.sheet_close_requested.emit()
						room.open_plot_tray(index, "", true, false)
						return true
		if panel.get_slice(":", 0) in ["station", "stations"]:
			for station_id: String in panel.get_slice(":", 1).split("+"):
				if room.can_open_station_tray(station_id):
					Events.sheet_close_requested.emit()
					room.open_station_tray(station_id)
					return true
		var site := nature_site(world_id, place_id)
		if site != "" and room.can_open_nature_tray(site):
			Events.sheet_close_requested.emit()
			room.open_nature_tray(site)
			return true
	return false


static func _is_slot_upgrade(upgrade_id: String) -> bool:
	for station: Dictionary in Database.stations.values():
		if station.get("slot_upgrades", {}).has(upgrade_id) or station.get("capacity_upgrades", {}).has(upgrade_id):
			return true
	return false


## Painel do lugar + cartões de compra das construções que se compram ali (somem ao comprar).
static func _with_upgrades(panel: Control, upgrades: Array) -> Control:
	# Depósito: abre a Mochila naquele lugar, e a ampliação mora no botão "Ampliar" de lá. Embrulhar a tela aqui faria a
	# `Sheet` não a reconhecer e abrir a folha antiga, com os cartões de compra.
	if upgrades.is_empty() or panel.has_meta("bag_page") or bool(panel.get_meta("sheet_wood", false)):
		return panel
	var box := UiKit.vbox(10)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(panel)
	if panel.has_meta("sheet_size"):
		box.set_meta("sheet_size", panel.get_meta("sheet_size"))  # a altura pedida pelo painel vale para o conjunto
	box.add_child(SheetBuilder.LiveBox.new(func(cards: VBoxContainer) -> void:
		for id: String in upgrades:
			if not GameState.has_upgrade(id) and not _is_slot_upgrade(id):  # espaços de estação ficam na fileira de espaços
				ProgressionUi.upgrade_card(cards, id)))
	return box


static func open_npc(npc_id: String) -> void:
	if not GameState.progress.npc_visible(npc_id):
		return
	GameState.talk_to(npc_id)
	MissionTalk.open(npc_id)


## Balão sobre o personagem no mapa: "ready" (tem prêmio para entregar, ou dá para entregar a ele), "new" (pedido que
## ainda não se ouviu, nem aqui nem na tela de Missões) ou "".
static func npc_badge(npc_id: String, active_ids: Dictionary = {}) -> String:
	for prize: Dictionary in GameState.prizes.list:
		if str(prize.kind) != "chapter" and str(prize.npc) == npc_id:
			return "ready"
	var active := npc_active_quests(npc_id, active_ids)
	for id in active:
		if GameState.quest_error(id) == "":
			return "ready"
	var fresh := false
	for id in active:
		if not GameState.progress.seen.has("quest:" + id) and not GameState.progress.seen.has("talk:quest:" + id):
			if bool(Database.quests[id].get("secret", false)):
				return "secret"  # o selo Segredo vale mais que o "!" comum
			fresh = true
	return "new" if fresh else ""


## "Ir" de um passo que pede Passear junto: o primeiro passeio (o da Nina) começa direto; depois o "Ir"
## abre o menu de Passeios no portão da Praça, com o caminho pedido em destaque, para o jogador aprender onde fica.
static func open_leash(route: String) -> void:
	# O treino na coleira abre direto: não tem menu, nem energia, nem prêmio.
	if route == "training":
		LeashWalk.start("training")
		return
	# Passo que pede Passear junto (a ida à Praça, a Trilha): o "Ir" já começa o minijogo, sem menu no meio.
	if GameState.leash_required(route):
		var reason := GameState.leash_walk_error(route)
		if reason != "":
			Events.notice_requested.emit("error", reason, "")
			return
		LeashWalk.start(route)
		return
	var spot := Database.place_with_panel("walks")
	WalksUi.focus_route = route
	Events.world_requested.emit(str(spot[0]), str(spot[1]))


## Ações das salas e dos botões "Ir": "place:<id>" | "npc:<id>" | "buy:<construção>" |
## "market:<aba>" ("market:sell:<item>" já com o item na cesta) | foco direto em "recipe:", "route:", "order:" ou "crop:" <id>.
static func run(world_id: String, action: String) -> void:
	if action == "growth":
		GrowthUi.open()
	elif action.begins_with("play:"):
		# Brincadeira sem fases (Corrida, Pega no ar!): começa direto, porque ela não mora no caminho do quintal.
		var closed := GameState.yard_error(action.trim_prefix("play:"))
		if closed != "":
			Events.toast_requested.emit(closed)
		else:
			YardPlay.start(action.trim_prefix("play:"))
	elif action.begins_with("leash:"):
		open_leash(action.trim_prefix("leash:"))
	elif action.begins_with("friend_visit:"):
		var reason := GameState.collect_friend_visit(action.trim_prefix("friend_visit:"))
		if reason != "":
			Events.toast_requested.emit(reason)
	elif action.begins_with("friend:"):
		FriendUi.open(action.trim_prefix("friend:"))
	elif action.begins_with("cookbook:"):
		for room: Node in (Engine.get_main_loop() as SceneTree).get_nodes_in_group("room_views"):
			if room is RoomView and room.world_id == world_id and room.is_visible_in_tree():
				if room.can_open_station_tray("stove"):
					room.open_station_tray("stove", action.trim_prefix("cookbook:"), true)
				else:
					open(world_id, "stove")
				return
	elif action.begins_with("recipe:"):
		var id := action.trim_prefix("recipe:")
		if Database.recipes.has(id):
			# No mundo da estação, a bandeja abre ao lado dela com a receita já escolhida.
			var station: String = Database.recipes[id].station
			for room: Node in (Engine.get_main_loop() as SceneTree).get_nodes_in_group("room_views"):
				if room is RoomView and room.world_id == world_id and room.is_visible_in_tree() and room.can_open_station_tray(station):
					Events.sheet_close_requested.emit()
					room.open_station_tray(station, id, true)
					return
			Events.sheet_requested.emit(Database.item_name(Database.recipe_output(Database.recipes[id])), SheetBuilder.station_view(Database.recipes[id].station, id))
	elif action.begins_with("route:"):
		var id := action.trim_prefix("route:")
		if Database.progression.activities.has(id):
			var data: Dictionary = Database.progression.activities[id]
			var target := Database.place_with_panel("routes:" + str(data.place))
			if target[0] == "nature":
				NatureUi.open_route(id)
			else:
				Events.sheet_requested.emit(data.name, ProgressionUi.routes_panel(data.place, id))
	elif action.begins_with("order:"):
		var id := action.trim_prefix("order:")
		if id == "special" or Database.progression.cart_catalog.has(id):
			SellUi.open_tab = "orders"
			SellUi.open_pack = id
			open("farm", "week_cart")
		elif Database.progression.orders.has(id):
			Events.sheet_requested.emit(Database.progression.orders[id].name, ProgressionUi.orders_panel(id))
	elif action.begins_with("crop:"):
		var id := action.trim_prefix("crop:")
		if Database.crops.has(id):
			if world_id == "farm":
				# No Sítio a bandeja de sementes abre no primeiro canteiro vazio, com a planta pedida em destaque.
				Events.plot_tray_requested.emit(id, -1)
			else:
				Events.sheet_requested.emit(Database.item_name(id), SheetBuilder.farm_view(id, Database.crops.get(id, {}).get("greenhouse", "") == "only"))
	elif action == "week:later":
		Events.toast_requested.emit("Quando ele crescer")
	elif action == "week:orchard":
		Events.toast_requested.emit("Continue a História")
	elif action == "week:coop":
		Events.toast_requested.emit("Continue a História")
	elif action.begins_with("shop:"):
		var pack := action.trim_prefix("shop:")
		var shop_id := str(Database.progression.shop_items.get(pack, {}).get("shop", ""))
		if shop_id == "week_cart":
			SellUi.open_tab = "buy"
			SellUi.open_pack = pack
			open("farm", "week_cart")
		elif shop_id != "" and GameState.shop_error(shop_id) == "":
			SellUi.open_tab = "buy"
			SellUi.open_pack = pack
			var shop: Dictionary = Database.shop(shop_id)
			Events.sheet_requested.emit(str(shop.get("name", "Banca")), ProgressionUi.market_panel("sell", str(shop.get("world", world_id))))
		elif shop_id != "":
			Events.toast_requested.emit(GameState.shop_error(shop_id))
	elif action.begins_with("market:"):
		var orders := action.get_slice(":", 1) == "orders"
		if not orders and action.get_slice_count(":") > 2:  # "market:sell:<item>": a venda já com ele na cesta
			SellUi.open_tab = "sell"
			SellUi.open_item = action.get_slice(":", 2)
		Events.sheet_requested.emit("Encomendas" if orders else "Vender", ProgressionUi.market_panel("orders" if orders else "sell", world_id))
	elif action.begins_with("npc:"):
		open_npc(action.trim_prefix("npc:"))
	elif action.begins_with("buy:"):
		var upgrade := action.trim_prefix("buy:")
		var data: Dictionary = Database.progression.upgrades.get(upgrade, {})
		if data.has("kit") and not GameState.has_upgrade(upgrade):
			var kit := str(data.kit)
			var lock := GameState.shop_item_locked(kit)
			if lock != "":
				Events.toast_requested.emit(lock)
			else:
				run(world_id, "shop:" + kit)
		else:
			Events.sheet_requested.emit(str(data.get("name", "Construir")), ProgressionUi.purchase(upgrade))
	elif action.begins_with("place:"):
		var id := action.trim_prefix("place:")
		if not open_tray(world_id, id):
			open(world_id, id)
	elif action != "":
		if not open_tray(world_id, action):
			open(world_id, action)


## "O que tem aqui?": linhas tocáveis; pronto ganha fundo verde, nunca botão primário.
static func world_list(world_id: String) -> Control:
	var live := SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		var world: Dictionary = Database.worlds.get(world_id, {})
		var list := UiKit.vbox(8)
		list.name = "PlacesList"
		box.add_child(list)
		for npc_id: String in visible_npcs(world_id):
			var badge := npc_badge(npc_id)
			list.add_child(_place_row("PlaceNpc_" + npc_id, ProgressionUi.npc_portrait(npc_id), str(Database.npcs.get(npc_id, {}).get("name", npc_id)), open_npc.bind(npc_id), badge, false))
		var places: Dictionary = world.get("places", {})
		for place_id: String in places:
			var place: Dictionary = places[place_id]
			if place.get("hidden", false) and not (place_id == "fishing" and GameState.current_rod() != ""):
				continue  # a lagoa só entra na lista depois da primeira vara
			var upgrade: String = place.get("upgrade", "")
			var dim := place_error(place) != "" or (upgrade != "" and not GameState.has_upgrade(upgrade))
			var mark := "ready" if place_alert(world_id, place_id) != "" else ""
			list.add_child(_place_row("Place_" + place_id, UiKit.ui_icon(place.get("icon", "")), str(place.name), open.bind(world_id, place_id), mark, dim))
	)
	live.set_meta("sheet_wood", true)  # a folha abre em madeira (opt-in da Sheet)
	live.set_meta("sheet_fit_content", true)  # a folha tem a altura do conteúdo (sem papel vazio embaixo)
	return live


## Linha de papel: pratinho com o ícone, nome e, à direita, selo ("new" = !, "ready" = medalhão) + cadeado ou seta. A linha inteira é tocável.
static func _place_row(node_name: String, texture: Texture2D, title: String, go: Callable, mark: String, dim: bool) -> Control:
	var card := MissionUi.card("card", Vector4i(10, 6, 12, 6), node_name, 10, 56.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := UiKit.hbox(10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MissionUi.body(card).add_child(row)
	var tile := HelpUi._plate(texture, "", 52.0, 64.0, "PlaceIcon")
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tile)
	var label := StepCardUi.wood(title, 18)
	label.name = "PlaceName"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	if mark == "ready":
		row.add_child(StepCardUi.done_medal(24.0, "PlaceReady"))
	elif mark == "secret":
		var tag := UiKit.secret_tag()
		tag.name = "PlaceSecret"
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tag)
	elif mark == "new":
		row.add_child(Marks.novelty(26.0, "PlaceNew"))
	if dim:
		tile.modulate.a = 0.55
		label.modulate.a = 0.6
		var lock := UiKit.icon(load(HomeUi.DIR + "farm_lock.png") as Texture2D, 22)
		lock.name = "PlaceLock"
		lock.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(lock)
	else:
		row.add_child(UiKit.ctl("chev", 22, Palette.WOOD_INK))
	var tap := BagUi.plain_button(go)
	tap.name = "PlaceGo"
	card.add_child(tap)
	return card


## Ação do lugar onde a construção é feita (usada quando a sala não tem o "+" dela).
static func upgrade_place_action(upgrade_id: String) -> String:
	var spot := Database.place_of_upgrade(upgrade_id)[1]
	if spot == "plots":
		return "plot"
	return "place:" + spot if spot != "" else ""


## Ação da sala (objeto ou zona de rooms/<id>.json) que representa o destino do "Ir",
## para a seta apontar: "place:stove", "npc:bloblo", "market:orders" ou "plot".
static func highlight_action(place: String) -> String:
	if place.begins_with("friend:") or place.begins_with("friend_visit:"):
		return place
	if place.begins_with("market:"):
		return "market:" + place.get_slice(":", 1)  # "market:sell:<item>" aponta o mesmo lugar
	if place == "" or place.begins_with("npc:"):
		return place
	var id := place.get_slice(":", 1) if ":" in place else place
	var spot := id
	match place.get_slice(":", 0) if ":" in place else "place":
		"play":
			spot = "week_yard"
		"cookbook":
			spot = "stove"
		"recipe":
			spot = Database.place_with_panel("station:" + str(Database.recipes.get(id, {}).get("station", "")))[1]
		"route":
			spot = Database.place_with_panel("routes:" + str(Database.progression.activities.get(id, {}).get("place", "")))[1]
		"leash":
			spot = Database.place_with_panel("walks")[1]
		"order":
			return "place:stall" if MarketUi.is_contract(id) else "place:orders"
		"crop":
			return "plot"
		"shop":
			var shop_place := str(Database.shop(str(Database.progression.shop_items.get(id, {}).get("shop", ""))).get("place", ""))
			return "place:" + shop_place if shop_place != "" else ""
		"buy":
			return "buy:" + id  # seta no "+" do objeto; RoomView.point_at cai no lugar se não houver "+"
	if spot == "week_show":
		spot = "week_training"  # o Show acontece no palco de truques (a plateia já está no desenho)
	if spot == "plots":
		return "plot"
	return "place:" + spot if spot != "" else ""


## Personagens do mundo que a história já apresentou.
static func visible_npcs(world_id: String) -> Array[String]:
	var result: Array[String] = []
	for npc_id: String in Database.worlds.get(world_id, {}).get("npcs", []):
		if GameState.progress.npc_visible(npc_id) and not Database.npcs.get(npc_id, {}).get("decor", false):
			result.append(npc_id)
	return result


## Novidade para a tela "Novo!": { icon, name, target } (target no formato de Places.go).
static func unlock_view(key: String) -> Dictionary:
	var kind := key.get_slice(":", 0)
	var id := key.get_slice(":", 1)
	match kind:
		"personality":
			return {"icon": UiKit.ui_icon("tab_pet"), "name": Database.growth.personality.unlock, "target": {"growth": true}}
		"feature":
			var feature: Dictionary = Database.progression.features.get(id, {})
			return {"icon": UiKit.ui_icon(feature.get("icon", "")), "name": feature.get("name", id), "target": feature.get("go", {})}
		"world":
			var world: Dictionary = Database.worlds.get(id, {})
			return {"icon": UiKit.ui_icon(world.get("icon", "")), "name": world.get("name", id), "target": {"world": id, "place": ""}}
		"place":
			var world_id := id.get_slice("/", 0)
			var place: Dictionary = Database.worlds.get(world_id, {}).get("places", {}).get(id.get_slice("/", 1), {})
			return {"icon": UiKit.ui_icon(place.get("icon", "")), "name": place.get("name", id), "target": {"world": world_id, "place": id.get_slice("/", 1)}}
		"npc":
			return {"icon": ProgressionUi.npc_portrait(id), "name": Database.npcs.get(id, {}).get("name", id), "target": {"world": Database.npc_world(id), "place": "npc:" + id}}
		"walk":
			var postcard := WalkResult.postcard_texture(GameState.walk_postcard(id))
			return {"icon": postcard if postcard else UiKit.ui_icon("action_walk"), "name": GameState.walk_def(id).get("name", id), "target": {"world": "park", "place": "walk"}}
	return {}


static func _list_button(box: VBoxContainer, button: Button) -> void:
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 40)
	button.custom_minimum_size = Vector2(0, 56)
	box.add_child(button)


# --- Avisos ("tem coisa pronta aqui") -------------------------------------------------

## Mundo liberado? "" ou o motivo (requisitos de worlds.json).
static func world_error(world_id: String) -> String:
	return GameState.requirement_error(Database.worlds.get(world_id, {}).get("requirements", {}))


## Se o único requisito que falta do mundo é um Passear junto (`leash_walk:<rota>`) ou a caminhada até a Praça
## (`leash_training`, devolve "training"), devolve a rota; senão "".
static func world_leash_route(world_id: String) -> String:
	var requirements: Dictionary = Database.worlds.get(world_id, {}).get("requirements", {})
	var stats: Dictionary = requirements.get("stats", {})
	for key: String in stats:
		if (key.begins_with("leash_walk:") or key == "leash_training") and GameState.progress.stat(key) < int(stats[key]):
			var rest := requirements.duplicate(true)
			(rest.stats as Dictionary).erase(key)
			if GameState.requirement_error(rest) == "":
				return "training" if key == "leash_training" else key.trim_prefix("leash_walk:")
	return ""


## Erro (ou "") de começar essa rota do Passear junto; "training" é a caminhada de treino (sem energia).
static func leash_route_error(route: String) -> String:
	return GameState.leash_training_error() if route == "training" else GameState.leash_walk_error(route)


## Mostra o capítulo de abertura e a história/missão exigida, conforme pedido do Vitor.
static func unlock_hint(world_id: String) -> Dictionary:
	var requirements: Dictionary = Database.worlds.get(world_id, {}).get("requirements", {})
	if requirements.has("chapter"):
		var chapters: Array = Database.progression.get("chapters", [])
		var index := int(requirements.chapter) - 1
		if index >= 0 and index < chapters.size():
			return {"icon": UiKit.ui_icon("tab_tasks"), "text": "Abre no capítulo %d\n%s" % [index + 1, str(chapters[index].name)]}
	for quest_id: String in requirements.get("quests", []) + requirements.get("story_gate", []):
		if not GameState.progress.claimed_quests.has(quest_id):
			var quest: Dictionary = Database.quests.get(quest_id, {})
			var chapter := int(quest.get("chapter", 0))
			var text := "Depois de: " + str(quest.get("name", quest_id))
			if chapter > 0:
				text = "Abre no capítulo %d\n%s" % [chapter, text]
			return {"icon": ProgressionUi.npc_portrait(str(quest.get("npc", ""))), "text": text}
	var world_hint: String = str(Database.worlds.get(world_id, {}).get("map_locked_hint", ""))
	if world_hint != "":  # mundos que abrem por um passeio (Praça, Natureza): a dica do mapa
		return {"icon": UiKit.ctl_icon("lock"), "text": world_hint}
	return {"icon": UiKit.ctl_icon("lock"), "text": world_error(world_id)}


## Texto curto se o personagem tem missão com recompensa pronta.
static func npc_alert(npc_id: String) -> String:
	for id: String in Database.quests:
		if Database.quests[id].npc == npc_id and GameState.quest_error(id) == "":
			return "Missão pronta: " + str(Database.quests[id].name)
	return ""


## Missões em andamento (liberadas e ainda não recebidas) do personagem.
## `active_ids` (opcional) = passos ativos como conjunto ({id: true}, ver `active_step_set`): quem consulta vários
## personagens de uma vez calcula uma vez só. Principal/linha só estão liberadas se forem o passo ativo.
static func npc_active_quests(npc_id: String, active_ids: Dictionary = {}) -> Array[String]:
	var result: Array[String] = []
	if active_ids.is_empty():
		active_ids = active_step_set()
	for id: String in Database.quests:
		var quest: Dictionary = Database.quests[id]
		if quest.npc != npc_id or GameState.progress.claimed_quests.has(id):
			continue
		var kind: String = quest.get("kind", "side")
		if kind == "main" or kind == "line":
			if not active_ids.has(id):
				continue
		elif not GameState.quest_unlocked(id):
			continue
		result.append(id)
	return result


## Passos ativos de todas as linhas como conjunto ({quest_id: true}).
static func active_step_set() -> Dictionary:
	var set := {}
	for id: String in GameState.progress.active_steps().values():
		set[id] = true
	return set


## "1 pronto!" / "3 prontos!" (glossário: Pegar o que ficou pronto).
static func ready_text(count: int) -> String:
	return "1 pronto!" if count == 1 else "%d prontos!" % count


## Texto curto se o lugar tem algo pronto (colheita, produção, rota que voltou).
static func place_alert(world_id: String, place_id: String) -> String:
	var place: Dictionary = Database.worlds.get(world_id, {}).get("places", {}).get(place_id, {})
	var panel: String = place.get("panel", "")
	if panel == "farm":
		var ready := 0
		for i in GameState.usable_plot_indices():
			if GameState.plot_status(i) == "ready":
				ready += 1
		return ready_text(ready) if ready > 0 else ""
	if world_id == "nature" and Database.progression.nature_sites.has(place_id):
		var count := GameState.gathering_ready_count(place_id)
		if count > 0:
			return ready_text(count)
		if not GameState.gathering_jobs(place_id).is_empty():
			return "Buscando"
	for part in Database.panel_parts(panel):
		var arg := part.get_slice(":", 1)
		if part.begins_with("station:") and GameState.has_upgrade(arg):
			var count := GameState.station(arg).ready_count(GameState.now())
			if count > 0:
				return ready_text(count)
		if part.begins_with("routes:"):
			var activity: Dictionary = GameState.progress.activity
			if not activity.is_empty() and Database.progression.activities.get(activity.id, {}).get("place", "walk") == arg:
				return "Pronto! Pegue" if GameState.activity_remaining() == 0 else "Em andamento (%s)" % TimeText.short(GameState.activity_remaining())
	return ""


## Trabalhos EM ANDAMENTO por mundo (canteiros crescendo, filas das estações, coletas da Natureza, rota e passeio):
## a contraparte de `GameState.world_ready_counts`, só consulta. Mundos fechados não entram.
static func world_busy_counts() -> Dictionary:
	var counts: Dictionary = {}
	var now := GameState.now()
	var farm_world: String = Database.place_with_panel("farm")[0]
	for i: int in GameState.usable_plot_indices():
		if GameState.plot_status(i) == "growing":
			_add_busy(counts, farm_world, 1)
	for id: String in Database.stations:
		if GameState.has_upgrade(id):
			var waiting := 0
			for entry: Dictionary in GameState.station(id).queue:
				if float(entry["ready_at"]) > now:
					waiting += 1
			_add_busy(counts, Database.place_with_panel("station:" + id)[0], waiting)
	for site: String in Database.progression.get("nature_sites", {}):
		if GameState.gathering_slots(site) > 0:
			var working := GameState.gathering_jobs(site).size() - GameState.gathering_ready_count(site)
			_add_busy(counts, Database.place_with_panel("routes:" + str(Database.progression.nature_sites[site].groups[0]))[0], working)
	if GameState.walking():
		_add_busy(counts, Database.place_with_panel("walks")[0], 1)
	if not GameState.progress.activity.is_empty() and GameState.activity_remaining() > 0:
		var route: Dictionary = Database.progression.activities.get(str(GameState.progress.activity.get("id", "")), {})
		_add_busy(counts, Database.place_with_panel("routes:" + str(route.get("place", "")))[0], 1)
	return counts


static func _add_busy(counts: Dictionary, world: String, amount: int) -> void:
	if amount <= 0 or not Database.worlds.has(world): return
	if GameState.requirement_error(Database.worlds[world].get("requirements", {})) != "": return
	counts[world] = int(counts.get(world, 0)) + amount


## Avisos de um mundo inteiro (cartões do mapa).
## Resumo do carrossel: categorias independentes, sem transformar achado em coleta ou missão.
static func world_summary(world_id: String) -> Dictionary:
	var result := {"missions": 0, "rewards": 0, "collections": 0, "finds": 0, "treasure": 0, "busy": 0}
	if world_error(world_id) != "": return result
	result.busy = int(world_busy_counts().get(world_id, 0))
	var pending := int(GameState.finds.worlds.get(world_id, {}).get("pending", 0))
	result.finds = 1 if pending > 0 else 0
	result.collections = maxi(0, int(GameState.world_ready_counts().get(world_id, 0)) - int(result.finds))
	for npc_id: String in visible_npcs(world_id):
		for id: String in npc_active_quests(npc_id):
			if GameState.quest_error(id) == "": result.rewards += 1
			elif not GameState.progress.seen.has("quest:" + id): result.missions += 1
	if not GameState.treasure_opened() and GameState.requirement_error(Database.progression.get("treasure", {}).get("requirements", {})) == "":
		for object: Dictionary in Database.room(str(Database.worlds[world_id].get("room", ""))).get("objects", []):
			if str(object.get("action", "")) == "treasure":
				result.treasure = 1
				break
	return result


static func world_alerts(world_id: String) -> PackedStringArray:
	var alerts: PackedStringArray = []
	var world: Dictionary = Database.worlds.get(world_id, {})
	for npc_id: String in visible_npcs(world_id):
		if npc_alert(npc_id) != "":
			alerts.append("Missão pronta com " + str(Database.npcs[npc_id].name))
	for place_id: String in world.get("places", {}):
		var alert := place_alert(world_id, place_id)
		if alert != "" and not alert.begins_with("Em andamento"):
			alerts.append("%s: %s" % [world.places[place_id].name, alert])
	return alerts

## Destino estruturado de um objetivo; não depende de texto traduzido.
static func goal_target(goal: Dictionary) -> Dictionary:
	var key: String = goal.get("key", "")
	match str(goal.get("type", "")):
		"growth_req": return TaskHelp.describe("growth_req", key).target
		"growth": return {"growth": true, "hint": "Tiro → Crescimento"}
		"courage":
			# Passeios na Praça; com a Praça fechada o "Ir" some.
			if world_error("park") != "":
				return {}
			return _panel_target("walks")
		"owned":
			if Database.progression.upgrades.has(key):
				# Compra/construção: vai ao "+" do objeto (seta) e abre a compra com o que é preciso ter.
				return {"world": Database.progression.upgrades[key].world, "place": "buy:" + key, "hint": str(Database.progression.upgrades[key].get("verb", "Construir")) + ": " + str(Database.progression.upgrades[key].name)}
		"coins":
			return _panel_target("sell")
		"chapter":
			return {"screen": "tasks", "hint": "Continue os passos da história."}
		"quest":
			# Cruzamento: vai até o passo da outra linha (ex.: a vovó Bloblo).
			if Database.quests.has(key):
				return quest_target(key)
		"project":
			var project_go: Dictionary = Database.project(key).get("go", {})
			if not project_go.is_empty():
				return project_go
		"cart_dish":
			return {"world": "house", "place": "recipe:" + str(goal.get("recipe", "")), "spot": "stove"}
		"have", "deliver":
			for source: Dictionary in Database.item_sources(key):
				var target := goal_target(source)
				if not target.is_empty():
					return target
		"skill":
			var panels := {"agriculture": "farm", "cooking": "station:stove", "commerce": "sell", "adventure": "routes:walk"}
			return _panel_target(panels.get(key, ""))
		"stat":
			if key == "open:album": return {"notebook": "album", "hint": "Tiro → botão Álbum"}
			if key == "open:growth":
				return {"growth": true, "hint": "Tiro → Crescimento"}
			if key == "album_tutorial":
				return {"notebook": "album", "hint": "Tiro → botão Álbum"}
			if key == "trick_learned":
				return _panel_target("tricks")
			if key.begins_with("trick_learned:"):
				return TrickUi.lesson_target() if GameState.trick_is_lesson(key.trim_prefix("trick_learned:")) else _panel_target("tricks")
			if key.begins_with("project_use:"):
				var use_go: Dictionary = Database.project(key.trim_prefix("project_use:")).get("go", {})
				if not use_go.is_empty():
					return use_go
			if key == "trick" or key.begins_with("trick:"):
				return {"screen": "pet", "hint": "Tiro → Truques"}
			if key.begins_with("friend_gift:"):
				return {"world": "park", "place": "friend:" + key.trim_prefix("friend_gift:")}
			if key in ["friend_gift", "friend_level"] or key.begins_with("friend_hearts:"):
				return _panel_target("friends")
			# Contadores da fase da Praça (encontro, calma, caminho, pratos com nome, pedidos de itens).
			if key.begins_with("friend_met:") or key.begins_with("play_duo:"):
				return {"world": "park", "place": "friend:" + key.get_slice(":", 1)}
			if key == "calm" or key.begins_with("route:"):
				return _panel_target("walks")
			if key.begins_with("cook_named:"):
				return {"world": "house", "place": "stove"}
			if key == "feed" or key.begins_with("feed:") or key.begins_with("feed_named:"):
				return {"screen": "pet", "care": "feed", "hint": "Tiro → Comida"}
			if key.begins_with("cart_item:"):
				return {"world": "farm", "place": "week_cart"}
			if key == "equip":
				return {"screen": "pet", "collection": true, "hint": "Tiro → Coleção → Vestir"}
			if key == "sew":
				return {"world": "park", "place": "sewing"}
			if key.begins_with("talk:"):
				var npc_id := key.trim_prefix("talk:")
				return {"world": Database.npc_world(npc_id), "place": "npc:" + npc_id, "hint": str(Database.npcs.get(npc_id, {}).get("name", ""))}
			if key.begins_with("open:"):
				var screen := key.trim_prefix("open:")
				if Database.worlds.has(screen):
					return {"world": screen, "place": "", "hint": "Mapa → " + str(Database.worlds[screen].name)}
				return {"screen": screen}
			if key == "fish" or key.begins_with("fish:") or key.begins_with("fish_") or key.begins_with("rod:") or key == "almanac_open" or key == "legend":
				return _panel_target("fishing")
			if key.begins_with("bought:"):
				# Comprou na banca: leva à loja que vende o item.
				for sold: Dictionary in Database.shops_selling(key.trim_prefix("bought:")):
					return goal_target({"type": "stat", "key": "shop:" + str(sold.id)})
			# A semana diz o pacote ou o produto exato: a banca abre já com ele.
			if key.begins_with("buy:") and Database.progression.shop_items.has(key.trim_prefix("buy:")):
				var pack := key.trim_prefix("buy:")
				return {"world": "farm", "place": "shop:" + pack, "hint": "Banca → " + str(Database.progression.shop_items[pack].name)}
			if key.begins_with("sold:farm:"):
				return {"world": "farm", "place": "market:sell:" + key.trim_prefix("sold:farm:"), "hint": "Banca → Vender"}
			if key == "leash_training":
				return {"world": str(Database.place_with_panel("walks")[0]), "place": "leash:training", "leash": "training", "hint": "Caminhada até a Praça"}
			if key.begins_with("leash_walk:"):
				return {"world": str(Database.place_with_panel("walks")[0]), "place": "leash:" + key.trim_prefix("leash_walk:"), "leash": key.trim_prefix("leash_walk:"), "hint": "Passear junto"}
			if key == "walk" or key.begins_with("walk:") or key.begins_with("walk_"):
				return _panel_target("walks")
			if key in ["harvest", "water"] or key.begins_with("harvest:"):
				return _panel_target("farm")
			if key in ["path_stage", "path_stars", "path_gate"]:
				return {"world": "farm", "place": "week_yard"}
			if key == "lake_stars" or key.begins_with("lake_place:"):
				return {"world": "farm", "place": "fishing"}
			if key == "play_stars":
				return {"world": "farm", "place": "week_yard" if GameState.yard_open("ball") else "fishing"}
			if key == "find" or key.begins_with("find:"):
				var world := key.trim_prefix("find:") if key.begins_with("find:") else "farm"
				if key == "find":
					for id: String in GameState.finds.worlds:
						if int(GameState.finds.worlds[id].pending) > 0:
							world = id
							break
				return {"world": world, "place": "find", "hint": "Cavar onde o Tiro farejou"}
			if key.begins_with("shop:"):
				var shop: Dictionary = Database.shop(str(Database.progression.shop_items.get(key.trim_prefix("shop:"), {}).get("shop", "")))
				return {"world": str(shop.get("world", "farm")), "place": key, "spot": str(shop.get("place", ""))}
			if key == "sold:village": return {"world": "village", "place": "market"}
			if key in ["trade", "sold"]:
				return {"world": "village", "place": "market"} if GameState.requirement_error(Database.worlds.village.get("requirements", {})) == "" else {"world": "farm", "place": "early_market"}
			if key == "contracts":
				return {"world": "village", "place": "stall"}
			if key.begins_with("order:"):
				var order_id := key.trim_prefix("order:")
				return {"world": "village", "place": "order:" + order_id, "spot": "stall" if MarketUi.is_contract(order_id) else "orders"}
			if key == "orders":
				return _panel_target("orders")
			if key == "storage_upgrades":
				# Ampliar um depósito qualquer: leva à próxima ampliação de um que já existe (sítio ou casa).
				var next := ""
				for depot: String in Database.progression.storage:
					var candidate := GameState.storage_next_upgrade(depot)
					if candidate != "" and GameState.has_upgrade(str(Database.progression.storage[depot].building)):
						next = candidate
						break
				return goal_target({"type": "owned", "key": next if next != "" else "silo"})
			if key == "wish" or key.begins_with("wish:"):
				return {"screen": "pet", "care": "wish", "hint": "Tiro → desejo"}
			if key in ["bathe", "shampoo_bath", "play", "pet", "care_useful"] or key.begins_with("care_useful:"):
				if key in ["bathe", "shampoo_bath", "play"]:
					return {"screen": "pet", "care": "ball" if key == "play" else "sponge", "hint": "Tiro → Brincar" if key == "play" else "Tiro → Banho"}
				return {"screen": "pet", "hint": "Tiro → cuidar e brincar"}
			if key == "explore":
				return _panel_target("routes:walk")
			if key.begins_with("orchard:"):
				return {"world": "farm", "place": "orchard"}
			if key.begins_with("activity:"):
				var route_id := key.trim_prefix("activity:")
				var route: Dictionary = Database.progression.activities.get(route_id, {})
				if not route.is_empty():
					var target := _panel_target("routes:" + str(route.place))
					if not target.is_empty():
						target["spot"] = target.place
						target["place"] = "route:" + route_id
					return target
			if key in ["produce", "production_jobs"]:
				return _panel_target("station:stove")
			if key.begins_with("produce:"):
				for recipe: Dictionary in Database.recipes.values():
					if Database.recipe_output(recipe) == key.trim_prefix("produce:"):
						return _panel_target("station:" + str(recipe.station))
	return {}


static func _panel_target(panel: String) -> Dictionary:
	var location := Database.place_with_panel(panel)
	if location[0] == "":
		return {}
	# Encomendas ficam na aba própria da Feira.
	var place := location[1]
	return {"world": location[0], "place": place, "hint": "%s → %s" % [Database.worlds[location[0]].name, Database.worlds[location[0]].places[location[1]].name]}


## O destino de um passo: o escrito para ele em `goal_go`; no primeiro, o `go` da missão (que já abre a receita ou a
## compra certa); nos outros, o do próprio objetivo. Dar uma comida que ainda não existe leva a fazê-la.
static func _step_target(quest: Dictionary, objective: Dictionary) -> Dictionary:
	var key := str(objective.get("key", ""))
	var written: Dictionary = quest.get("goal_go", {}).get(key, {})
	var first: Dictionary = quest.goals[0]
	if written.is_empty() and ((str(first.type) == str(objective.type) and str(first.get("key", "")) == key) or not _food_ready(key)):
		written = quest.get("go", {})
	if written.is_empty():
		written = goal_target(objective)
	return (written if not written.is_empty() else quest.get("go", {})).duplicate()


## Falso só quando o passo é dar uma comida (`feed:<item>`, `feed_named:<prato>`) e não há nenhuma pronta.
static func _food_ready(key: String) -> bool:
	var asked := key.get_slice(":", 1)
	if key.begins_with("feed:"):
		return GameState.inventory.count(asked) > 0
	if not key.begins_with("feed_named:"):
		return true
	for item: String in GameState.inventory.counts:
		var dish := GameState.dish_of_item(item) if GameState.inventory.count(item) > 0 else {}
		if not dish.is_empty() and str(DishRules.named(str(dish.type), dish.ingredients).get("id", "")) == asked:
			return true
	return false


## Falta fazer ou comprar algo antes de entregar? A frase do pedido (`prep` do objetivo) e o Ir seguem a mesma conta.
static func goal_needs_prep(id: String, goal: Dictionary) -> bool:
	var key := str(goal.get("key", ""))
	var stock: Dictionary = Database.quests.get(id, {}).get("goal_stock_go", {})
	if not stock.is_empty() and key == str(stock.get("key", "")):
		return GameState.inventory.count(str(stock.item)) == 0
	match str(goal.get("type", "")):
		"week_dish":
			return not GameState.inventory.counts.keys().any(func(item: String) -> bool: return GameState.week_meal_in_group(item, key))
		"week_delivered":
			return GameState.inventory.count(key) == 0
	if key == "cart_special":
		return not GameState.cart_order_ids().any(func(order: String) -> bool:
			return bool(Database.progression.cart_catalog.get(order, {}).get("special", false)) and GameState.order_error(order) == "")
	return false


## Primeiro objetivo pendente, com substituições opcionais do conteúdo.
static func quest_target(id: String, objective: Dictionary = {}) -> Dictionary:
	var quest: Dictionary = Database.quests[id]
	# Presente do crescimento já na mão: o destino é o Tiro (botão "Dar"), não a Mochila nem o painel.
	var gift_goal: Dictionary = objective if not objective.is_empty() else ProgressionUi.current_goal(id)
	if str(gift_goal.get("type", "")) == "week_delivered" and GameState.deliverable_gifts().has(str(gift_goal.get("key", ""))):
		return {"screen": "pet", "hint": "Tiro → Dar"}
	if not objective.is_empty() and GameState.week_quest_day(id) == 0:
		return _step_target(quest, objective)
	var goal: Dictionary = objective
	if goal.is_empty():
		goal = ProgressionUi.current_goal(id)
	var key := str(goal.get("key", ""))
	var targets: Dictionary = quest.get("goal_go", {})
	var stock: Dictionary = quest.get("goal_stock_go", {})
	var result: Dictionary = targets.get(key, quest.get("go", goal_target(goal))).duplicate()
	if goal_needs_prep(id, goal) and quest.has("go"):
		result = quest.go.duplicate()
	# O conteúdo pode personalizar o texto/destino da Home sem perder a indicação do desejo.
	if result.get("screen", "") == "pet" and goal_target(goal).get("care", "") == "wish":
		result["care"] = "wish"
	if quest.has("hint"):
		result["hint"] = quest.hint
	return result


## "Onde": [ícone do mundo] › [ícone do lugar] Nome. Aba Tiro: [Tiro]. null se não houver lugar.
static func target_view(target: Dictionary) -> HBoxContainer:
	var row := UiKit.hbox(6)
	if target.get("screen", "") == "pet" or target.has("growth"):
		row.add_child(UiKit.icon(UiKit.ui_icon("tab_pet"), 32))
		row.add_child(UiKit.fill_label("Tiro", &"SmallLabel"))
		return row
	var world: Dictionary = Database.worlds.get(target.get("world", ""), {})
	if world.is_empty():
		row.free()
		return null
	var place: String = target.get("place", "")
	var texture: Texture2D = null
	var place_name := ""
	if place.begins_with("buy:"):
		var upgrade: Dictionary = Database.progression.upgrades.get(place.trim_prefix("buy:"), {})
		texture = UiKit.ui_icon(upgrade.get("icon", ""))
		place_name = upgrade.get("name", "")
	elif place.begins_with("npc:"):
		texture = ProgressionUi.npc_portrait(place.trim_prefix("npc:"))
		place_name = Database.npcs.get(place.trim_prefix("npc:"), {}).get("name", "")
	else:
		# "spot" = lugar de destinos com foco ("recipe:...", "route:..."); "market:<aba>" = a Feira.
		var place_id: String = target.get("spot", place.trim_prefix("place:"))
		if place_id.begins_with("market:"):
			place_id = Database.place_with_panel("sell")[1]
		var data: Dictionary = world.get("places", {}).get(place_id, {})
		texture = UiKit.ui_icon(data.get("icon", ""))
		place_name = data.get("name", "")
	row.add_child(UiKit.icon(UiKit.ui_icon(world.get("icon", "")), 32))
	if place_name != "":
		row.add_child(UiKit.short_label("›", &"SmallLabel"))
		row.add_child(UiKit.icon(texture, 32))
		row.add_child(UiKit.fill_label(place_name, &"SmallLabel"))
	else:
		row.add_child(UiKit.fill_label(world.get("name", ""), &"SmallLabel"))
	return row


static func go(target: Dictionary) -> void:
	Events.sheet_close_requested.emit()
	if target.has("farewell"):
		WeekStoryUi.open_farewell()
	elif target.has("leash"):
		open_leash(str(target.leash))
	elif target.has("meal"):
		MealUi.open_today()
	elif target.has("kitchen"):
		RecipeBookUi.open_kitchen(str(target.kitchen))
	elif target.has("intro"):
		Events.screen_requested.emit(&"tasks")
	elif target.get("feed", false):
		Events.screen_requested.emit(&"pet")
		Events.care_requested.emit("feed")
	elif target.has("storage"):
		Events.sheet_requested.emit(GameState.storage_name(str(target.storage)), SheetBuilder.inventory_view(str(target.storage)))
	elif target.has("notebook"):
		Events.screen_requested.emit(&"pet")
		PetNotebook.open(str(target.notebook))  # "album" abre a `AlbumScreen`
	elif target.has("growth"):
		GrowthUi.open()
	elif target.has("screen"):
		Events.screen_requested.emit(StringName(target.screen))
		if target.has("care"):
			Events.care_requested.emit(str(target.care))
		if bool(target.get("collection", false)):
			Events.sheet_requested.emit("Coleção", ProgressionUi.collection_panel())
	elif target.has("world"):
		var place := str(target.get("place", ""))
		if place == "market:sell" and target.has("item"):
			place += ":" + str(target.item)
		Events.world_requested.emit(target.world, place)
