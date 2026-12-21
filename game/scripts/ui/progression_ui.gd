class_name ProgressionUi
extends RefCounted
## Painéis da progressão, abertos pelos lugares dos mundos (Places) e pelas Missões:
## personagem (missões), construir por mundo, vender, encomendas, rotas, atributos e coleção.
## Conteúdo, requisitos e recompensas vêm dos JSON; ações passam pelo GameState.


# --- Personagens e missões ------------------------------------------------------

## Falas curtas, avançadas por toque. Fechar antes do fim permite rever a apresentação.
static func npc_introduction(npc_id: String, index: int = 0) -> Control:
	var npc: Dictionary = Database.npcs[npc_id]
	var lines: Array = npc.get("introduction", [])
	var box := UiKit.vbox(12)
	box.name = "NpcIntroduction"
	box.set_meta("sheet_wood", true)  # a folha abre em madeira (opt-in da Sheet)
	box.set_meta("sheet_fit_content", true)  # a folha tem a altura do conteúdo (sem papel vazio embaixo)
	var advance := func() -> void:
		if index + 1 < lines.size():
			Events.sheet_requested.emit(npc.name, npc_introduction(npc_id, index + 1))
		else:
			GameState.mark_seen(["npc_intro:" + npc_id])
			# A conversa já cumpre o passo "falar com ela": entrega na hora e a folha de prêmio
			# leva direto à próxima missão (sem precisar procurar o Pegar na conversa).
			for id: String in Places.npc_active_quests(npc_id):
				if GameState.quest_error(id) == "":
					Events.sheet_close_requested.emit()
					claim_quest_fx(id, box.get_global_rect().get_center())
					return
			# Apresentação que termina levando a outro lugar (a Nina: "Vamos!" abre o painel de passeios, onde o guia ensina os dois botões).
			var after: Dictionary = npc.get("after_intro", {})
			if not after.is_empty():
				Events.sheet_close_requested.emit()
				Places.go.call_deferred(after)
				return
			# Conversa que já entregou o passo sozinha (auto_claim) fecha aqui: o próximo passo está na pílula.
			if bool(npc.get("close_after_intro", false)):
				Events.sheet_close_requested.emit()
				return
			Events.sheet_requested.emit(npc.name, npc_view(npc_id))
	var speech := npc_header(box, npc_id, str(lines[index]), true, true)
	# Cartõezinhos visuais da fala (`npcs.json → introduction_cards["<índice>"]`: ícone + uma linha), sem arte nova.
	for card: Dictionary in (npc.get("introduction_cards", {}) as Dictionary).get(str(index), []):
		var inner := StepCardUi.inner_card(box, "IntroCard_" + str(card.get("id", "")))
		var row := UiKit.hbox(10)
		var icon_id := str(card.get("icon", ""))  # "ctl:<nome>" = ícone liso de controle (ex.: relógio)
		row.add_child(UiKit.ctl(icon_id.trim_prefix("ctl:"), 40, Palette.WOOD_INK) if icon_id.begins_with("ctl:") else UiKit.icon(UiKit.ui_icon(icon_id), 40))
		var line := StepCardUi.wood(str(card.get("text", "")), 16)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(line)
		inner.add_child(row)
	if index == lines.size() - 1:
		var start := StepCardUi.go_button("Vamos!", advance)
		start.name = "IntroductionGo"
		box.add_child(start)
	else:
		var bubble := speech.find_parent("SpeechBubble") as Control
		bubble.mouse_filter = Control.MOUSE_FILTER_STOP
		UiKit.on_tap(bubble, advance)
		var next := StepCardUi.go_button("Continuar", advance)
		next.name = "IntroductionNext"
		next.size_flags_horizontal = Control.SIZE_SHRINK_END
		next.custom_minimum_size.x = 150.0
		if (npc.get("introduction_cards", {}) as Dictionary).has(str(index)):
			box.add_child(next)  # com cartõezinhos, o Continuar vem depois deles
		else:
			(bubble.get_child(1) as VBoxContainer).add_child(next)
	return box

## Personagem: saudação, missões ativas e atalhos para os lugares dele ("services").
static func npc_view(npc_id: String) -> Control:
	var album_line := GameState.album_talk(npc_id)
	var panel := UiKit.vbox(10)
	panel.set_meta("sheet_wood", true)  # a folha abre em madeira (opt-in da Sheet)
	panel.set_meta("sheet_fit_content", true)  # a folha tem a altura do conteúdo (sem papel vazio embaixo)
	var speech := npc_header(panel, npc_id, "", true, true)
	var speech_id := speech.get_instance_id()
	panel.add_child(SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		# O cabeçalho é irmão da lista e pode sair antes de uma atualização diferida.
		# Capturar só o id evita chamar uma lambda com o Label já liberado ao fechar.
		var current_speech := instance_from_id(speech_id) as Label
		if not is_instance_valid(current_speech): return
		var npc: Dictionary = Database.npcs.get(npc_id, {})
		var active := Places.npc_active_quests(npc_id)
		current_speech.text = album_line if album_line != "" else (str(Database.quests[active[0]].get("dialogue", "")) if not active.is_empty() else str(npc.get("greeting", "")))
		var hint := GameState.talk_hint(npc_id)
		if hint != "":
			# A pista de receita que ele acabou de contar fica no topo da conversa, no lugar de um aviso por cima.
			var clue := StepCardUi.inner_card(box, "RecipeHint")
			var title := UiKit.hbox(8)
			title.add_child(UiKit.icon(UiKit.ui_icon("ui_notebook"), 28))
			title.add_child(StepCardUi.wood("Pista de receita", 17))
			clue.add_child(title)
			var text := StepCardUi.wood(hint, 15)
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			clue.add_child(text)
		# História principal primeiro, depois as missões extras do personagem.
		active.sort_custom(func(a: String, b: String) -> bool: return story_chapter(a) > 0 and story_chapter(b) <= 0)
		for id in active:
			wood_quest_card(box, id)
		# Atalhos para os lugares que o personagem cuida: linhas de papel com o ícone no quadradinho bege.
		var world_id := Database.npc_world(npc_id)
		var services := UiKit.vbox(6)
		services.name = "NpcServices"
		box.add_child(services)
		for place_id: String in npc.get("services", []):
			var service_world := world_id
			var place: Dictionary = Database.worlds[world_id].places.get(place_id, {})
			if place.is_empty():
				# Personagem em dois mundos (o Guia): o serviço vale no mundo que tem o lugar.
				for other: String in Database.worlds:
					if npc_id in Database.worlds[other].get("npcs", []) and Database.worlds[other].places.has(place_id):
						service_world = other
						place = Database.worlds[other].places[place_id]
						break
			if place.is_empty() or Places.place_error(place) != "":
				continue
			var upgrade: String = place.get("upgrade", "")
			if upgrade != "" and not GameState.has_upgrade(upgrade):
				continue
			services.add_child(_service_row(service_world, place_id, place))
		# Sem serviços (Laís na casa com a história concluída) a lista vazia sai.
		if services.get_child_count() == 0:
			services.queue_free()
	))
	return panel


## Mesmo detalhe expandido de Pessoas, compartilhado com a conversa.
static func character_quest_detail(box: VBoxContainer, id: String) -> void:
	for goal: Dictionary in Database.quests[id].goals: box.add_child(quest_goal_strip(goal))
	var bottom := UiKit.hbox(4)
	var prizes := reward_chips(Database.quests[id].rewards)
	prizes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(prizes)
	var actions := UiKit.vbox(0)
	bottom.add_child(actions)
	quest_action(actions, id, false)
	box.add_child(bottom)


static func npc_quest_card(box: VBoxContainer, id: String, show_face: bool = true) -> void:
	var quest: Dictionary = Database.quests[id]
	var list := UiKit.list_card(box)
	var row := UiKit.list_row(npc_portrait(str(quest.npc)), str(quest.name), [], null, Callable(), GameState.quest_error(id) == "")
	var heading := row.get_child(0).get_child(0) as HBoxContainer
	(heading.get_child(1).get_child(0) as Label).theme_type_variation = &"StrongLabel"
	if not show_face:
		var face := heading.get_child(0)
		heading.remove_child(face)
		face.free()
	row.name = "LineCard_" + str(quest.get("line", id))
	list.add_child(row)
	var detail := UiKit.vbox(8)
	detail.name = "LineDetail_" + str(quest.get("line", id))
	(row.get_child(0) as VBoxContainer).add_child(detail)
	character_quest_detail(detail, id)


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


## Capítulo da história a que a missão pertence: a própria missão principal ou o marco da linha que a principal
## aponta (`shared_with`). 0 = missão extra (side quest) do personagem.
static func story_chapter(id: String) -> int:
	var quest: Dictionary = Database.quests.get(id, {})
	if quest.get("kind", "side") == "main":
		return maxi(1, int(quest.get("chapter", 1)))
	for other: String in Database.quests:
		var main: Dictionary = Database.quests[other]
		if main.get("kind", "side") == "main" and str(main.get("shared_with", "")) == id:
			return maxi(1, int(main.get("chapter", 1)))
	return 0


## Selo de tipo no topo do cartão da missão: "História" (dourado, estrela, "Cap. N") ou "Extra" (verde, discreto).
static func quest_kind_tag(id: String, compact: bool = false) -> Control:
	var chapter := story_chapter(id)
	var story := chapter > 0
	var tag := PanelContainer.new()
	tag.name = "QuestKind_" + id
	tag.set_meta("kind", "story" if story else "extra")
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := UiKit.surface(Palette.HONEY if story else Palette.GO_SOFT, 11)
	style.border_color = Palette.HONEY_EDGE if story else Palette.GO
	style.set_border_width_all(2)
	style.content_margin_left = 8.0
	style.content_margin_right = 9.0
	style.content_margin_top = 1.0
	style.content_margin_bottom = 1.0
	tag.add_theme_stylebox_override("panel", style)
	tag.custom_minimum_size.y = 24.0
	var row := UiKit.hbox(4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if story:
		var star := UiKit.ctl("spark", 14, Palette.HONEY_INK)
		star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(star)
	var ink := Palette.HONEY_INK if story else Palette.GO_INK
	var label := StepCardUi.wood(("História" if compact else "História · Cap. %d" % chapter) if story else "Extra", 13, ink)
	label.name = "QuestKindText"
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(label)
	tag.add_child(row)
	return tag


## Missão ativa na conversa, em madeira: cartão de papel com o nome, os objetivos (iguais ao mini-cartão do próximo
## passo), os prêmios e `?` + Ir/Pegar/Liberar espaço. Nomes mantidos: `LineCard_<linha>`, `LineDetail_<linha>`.
static func wood_quest_card(box: VBoxContainer, id: String) -> void:
	var quest: Dictionary = Database.quests[id]
	var line := str(quest.get("line", id))
	var inner := StepCardUi.inner_card(box, "LineCard_" + line)
	inner.add_child(quest_kind_tag(id))
	var heading := UiKit.hbox(6)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := StepCardUi.wood(str(quest.name), 17)
	title.name = "QuestTitle_" + id
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.custom_minimum_size.x = 120.0
	heading.add_child(title)
	if GameState.quest_error(id) == "":
		var ready := StepCardUi.done_medal(26.0, "QuestReady_" + id)
		ready.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		heading.add_child(ready)
	inner.add_child(heading)
	var detail := UiKit.vbox(8)
	detail.name = "LineDetail_" + line
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(detail)
	detail.add_child(StepCardUi.goal_list(id))
	var prizes := StepCardUi.reward_row(quest.get("rewards", {}))
	if prizes != null:
		detail.add_child(prizes)
	detail.add_child(StepCardUi.action_row(id, "npc"))


## Linha de serviço da conversa (papel creme): ícone do lugar no quadradinho bege, nome na fonte da madeira e seta.
static func _service_row(world_id: String, place_id: String, place: Dictionary) -> Control:
	var card := MissionUi.card("card", Vector4i(10, 6, 12, 6), "Service_" + place_id, 10, 56.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := UiKit.hbox(10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MissionUi.body(card).add_child(row)
	var tile := MissionUi.tile(UiKit.ui_icon(str(place.get("icon", ""))), "", "ServiceIcon", Vector2(44, 44))
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tile)
	var label := StepCardUi.wood(str(place.get("name", place_id)), 18)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	row.add_child(UiKit.ctl("chev", 22, Palette.WOOD_INK))
	var tap := BagUi.plain_button(Places.open.bind(world_id, place_id))
	tap.name = "ServiceGo_" + place_id
	card.add_child(tap)
	return card


static func quest_card(box: VBoxContainer, id: String) -> void:
	var quest: Dictionary = Database.quests[id]
	var card := UiKit.card(box, &"ReadyCardPanel" if GameState.quest_error(id) == "" else &"CardPanel")
	card.add_child(UiKit.label(quest.name, &"StrongLabel"))
	for goal: Dictionary in quest.goals:
		card.add_child(goal_row(goal, GameState.goal_value(goal)))
	card.add_child(reward_chips(quest.rewards))
	quest_action(card, id)


# --- Construir --------------------------------------------------------------------

static func purchase(id: String) -> Control:
	var unlock: Dictionary = Database.progression.upgrades[id].get("nature_unlock", {})
	if not unlock.is_empty():
		return NatureUi.panel(str(unlock.site))
	var panel := SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void: _v2_upgrade_card(box, id, Database.progression.upgrades[id]))
	panel.set_meta("purchase", id)
	_mark_card(panel)
	return panel


## Marca o conteúdo de uma compra: a `Sheet` o encaminha para a `PurchaseCard` (janela v2 do tamanho do conteúdo); sem a casca
## (teste isolado) a folha de madeira comum o recebe.
static func _mark_card(panel: Control) -> void:
	panel.set_meta("frame_card", true)
	panel.set_meta("sheet_wood", true)
	panel.set_meta("sheet_fit_content", true)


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


## Compra de terreno (canteiro) na janela v2: herói, "Terreno N", linha curta, pílula de moedas tem/precisa e o botão verde
## "Comprar" (ou o motivo no botão bloqueado). Nomes: `BuyPlot`, `PlotCost`, `LockHint`.
static func plot_purchase(index: int) -> Control:
	var panel := SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		var cost := GameState.plot_cost(index)
		_v2_hero(box, UiKit.ui_icon("tab_farm"), "Terreno %d" % (index + 1), "Mais um canteiro para plantar")
		if index < GameState.unlocked_plots:
			_v2_owned(box, "Este terreno já é seu!")
			return
		var have := GameState.coins >= cost
		var pills := _v2_pills(box)
		pills.add_child(FrameCard.pill("%d/%d" % [mini(GameState.coins, cost), cost], UiKit.ui_icon("coin"), "ok" if have else "missing", "PlotCost"))
		# Consulta das mesmas condições/textos de buy_plot; nunca chama a ação para obter o erro.
		var reason := ""
		if not GameState.has_upgrade("farm"):
			reason = "Compre a escritura do sítio primeiro"
		elif index != GameState.unlocked_plots:
			reason = "Compre o terreno %d primeiro" % (GameState.unlocked_plots + 1)
		elif cost < 0:
			reason = "Terreno indisponível"
		elif not have:
			reason = "Faltam %d moedas" % (cost - GameState.coins)
		if reason != "":
			box.add_child(FrameCard.locked_button(reason, "LockHint", TaskHelp.open.bind("upgrade", "farm"), FrameCard.inner_width(), UiKit.ui_icon("coin") if cost >= 0 and not have else null))
			return
		box.add_child(FrameCard.button("Comprar · %d" % cost, "green", FrameCard.inner_width(), "BuyPlot", func() -> void:
			var error := GameState.buy_plot(index)
			if error != "": Events.toast_requested.emit(error)
			else: Events.sheet_close_requested.emit(), UiKit.ui_icon("coin"))))
	_mark_card(panel)
	return panel


# --- Janela de compra v2 -------------------------------------------------------------------------------

## Cartão do herói: bolinha com o ícone (pixel em escala inteira), nome e uma linha de descrição. Nomes: `UpgradeCard`,
## `UpgradeHero`, `UpgradeName`, `UpgradeText`.
static func _v2_hero(box: VBoxContainer, icon: Texture2D, name_text: String, text: String) -> void:
	var card := FrameCard.card("UpgradeCard", false, 14, 12)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(card)
	var column := UiKit.vbox(6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	var plate := FrameCard.disc(icon, 88.0, "UpgradeHero", true, 64.0)
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(plate)
	var title := StepCardUi.wood(name_text, 22)
	title.name = "UpgradeName"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = 100.0
	column.add_child(title)
	var description := StepCardUi.wood(text, 15, Color(Palette.WOOD_INK, 0.85))
	description.name = "UpgradeText"
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.x = 100.0
	column.add_child(description)


## Linha de pílulas centralizada (ganho de espaço, ingredientes, moedas).
static func _v2_pills(box: VBoxContainer) -> HFlowContainer:
	var pills := HFlowContainer.new()
	pills.name = "UpgradePills"
	pills.alignment = FlowContainer.ALIGNMENT_CENTER
	pills.add_theme_constant_override("h_separation", 8)
	pills.add_theme_constant_override("v_separation", 6)
	pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(pills)
	return pills


## "Adquirido!" com o check verde `cv_check` (nunca o glifo "✓": a fonte da madeira não o tem).
static func _v2_owned(box: VBoxContainer, text: String) -> HBoxContainer:
	var done := UiKit.hbox(8)
	done.name = "UpgradeOwnedRow"
	done.alignment = BoxContainer.ALIGNMENT_CENTER
	done.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var check := TextureRect.new()
	check.name = "UpgradeDone"
	check.texture = FrameCard.check_icon()
	check.custom_minimum_size = Vector2(32, 32)
	check.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	check.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	check.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	done.add_child(check)
	var owned := StepCardUi.wood(text, 20, Palette.GO_INK)
	owned.name = "UpgradeOwned"
	done.add_child(owned)
	box.add_child(done)
	return done


## Compra de construção/ampliação na janela v2: herói, ganho de espaço e materiais em pílulas (verde = tem, vermelha = falta,
## tocar abre o "Como fazer"), e UMA ação: o botão verde "Construir · moeda N", o botão bloqueado com o motivo (tocar explica) ou
## "Adquirido!". Nomes: `UpgradeHero`, `SpaceChip`, `LockHint`, `BuildUpgrade`, `UpgradeDone`/`UpgradeOwned`.
static func _v2_upgrade_card(box: VBoxContainer, id: String, data: Dictionary) -> void:
	_v2_hero(box, UiKit.ui_icon(str(data.get("icon", ""))), str(data.name), str(data.description))
	var width := FrameCard.inner_width()
	if GameState.has_upgrade(id):
		_v2_owned(box, "Adquirido!")
		var place := Database.place_with_panel("station:" + id)
		if place[0] != "":
			box.add_child(FrameCard.button("Abrir " + str(Database.stations[id].name), "yellow", width, "OpenStation", Places.open.bind(place[0], place[1])))
		return
	var lock := GameState.requirement_error(data.get("requirements", {}))
	var space := GameState.storage_upgrade_preview(id)
	var pills := _v2_pills(box)
	if not space.is_empty():
		pills.add_child(FrameCard.pill("%d → %d" % [int(space.from), int(space.to)], UiKit.ui_icon(str(data.get("icon", ""))), "neutral", "SpaceChip"))
	for item: String in data.get("materials", {}):
		var need := int(data.materials[item])
		var have := GameState.inventory.count(item)
		pills.add_child(FrameCard.pill("%d/%d" % [have, need], Database.item_icon(item), "ok" if have >= need else "missing", "Need_" + item, TaskHelp.open.bind("item", item, need)))
	if pills.get_child_count() == 0:
		box.remove_child(pills)
		pills.free()
	if lock != "":
		box.add_child(FrameCard.locked_button(lock, "LockHint", TaskHelp.open.bind("upgrade", id), width))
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
		box.add_child(FrameCard.locked_button(message, "LockHint", TaskHelp.open.bind("upgrade", id), width, missing))
		return
	var cost := int(data.cost)
	var verb := str(data.get("verb", "Construir"))  # presente grátis (caminha, fogão da vovó) diz "Colocar"
	box.add_child(FrameCard.button("%s · %d" % [verb, cost] if cost > 0 else verb, "green", width, "BuildUpgrade", func() -> void:
		var error := GameState.buy_upgrade(id)
		if error == "": Events.sheet_close_requested.emit()
		else: Events.toast_requested.emit(error), UiKit.ui_icon("coin") if cost > 0 else null))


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

## "Chamar de volta" pede dois toques: vale até este instante (Unix).
static var _cancel_armed_until := 0.0


## Painel do portão da Praça, no molde das estações: um espaço em cima (o Tiro é um só) e os passeios embaixo.
## Liberados primeiro (do mais curto ao mais longo), depois só os 2 próximos bloqueados.
static func walks_panel() -> Control:
	# Madeira ilustrada (02/11/2026): a folha vive em `WalksUi`; o código liso abaixo ficou só como referência.
	var wood := WalksUi.build()
	wood.name = "WalksPanel"
	if true:
		return wood
	var panel := SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		if GameState.friend_walk_bonus() > 0:
			box.add_child(UiKit.label("Pipoca vai junto · +1 achado", &"SmallLabel"))
		if GameState.has_upgrade("walk_bag"):
			box.add_child(UiKit.label("Bolsinha de passeio · +1 achado", &"SmallLabel"))
		box.add_child(_walk_slot())
		var heading := UiKit.hbox(8)
		heading.add_child(UiKit.section("Passeios"))
		if GameState.progress.feature_unlocked("walk_diary"):
			var diary := UiKit.soft("Diário", func() -> void:
				Events.sheet_requested.emit("Diário de passeios", walk_diary()), UiKit.ui_icon("item_accessory_set"), true)
			diary.name = "WalkDiaryButton"
			heading.add_child(diary)
		box.add_child(heading)
		var open: Array[String] = []
		var closed: Array[String] = []
		for id: String in Database.walks.get("walks", {}):
			if bool(Database.walks.walks[id].get("hidden_list", false)):
				continue
			if GameState.walk_lock_error(id) == "":
				open.append(id)
			elif closed.size() < 2:
				closed.append(id)
		open.sort_custom(func(a: String, b: String) -> bool:
			return int(Database.walks.walks[a].seconds) < int(Database.walks.walks[b].seconds))
		for id: String in open:
			_walk_card(box, id, Database.walks.walks[id], false)
		for id: String in closed:
			_walk_card(box, id, Database.walks.walks[id], true))
	panel.name = "WalksPanel"
	panel.set_meta("sheet_actions", _walk_header_actions)
	return panel


static func _walk_header_actions() -> Array[Control]:
	var info := UiKit.ctl_button("info", func() -> void:
		TaskHelp.open("stat", "walk"), 32, "sunken")
	info.name = "WalksInfo"
	return [info]


## Espaço do passeio em bolinha: vazio, andando (tempo no anel) ou bagagem esperando; ao lado, o postal e a ação.
static func _walk_slot() -> Control:
	var strip := UiKit.hbox(10)
	strip.mouse_filter = Control.MOUSE_FILTER_PASS
	if GameState.walk_ready():
		return _baggage_slot(strip)
	if not GameState.walk_state.active():
		var empty := UiKit.slot_dot(SlotDot.EMPTY)
		empty.name = "WalkSlot"
		strip.add_child(empty)
		var hint := UiKit.fill_label("Escolha um passeio", &"SmallLabel")
		hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		strip.add_child(hint)
		return strip
	var entry: Dictionary = GameState.walk_state.current
	var remaining := GameState.walk_remaining()
	var seconds := maxf(1.0, float(entry.ready_at) - float(entry.started_at))
	var dot := UiKit.slot_dot(SlotDot.BUSY, UiKit.ui_icon("action_walk"), clampf(1.0 - remaining / seconds, 0.0, 1.0), TimeText.short(remaining))
	dot.name = "WalkSlot"
	strip.add_child(dot)
	var info := UiKit.vbox(6)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var heading := UiKit.hbox(8)
	heading.add_child(_postcard(GameState.walk_postcard(str(entry.id)), Vector2(64, 40)))
	heading.add_child(UiKit.fill_label(str(GameState.walk_def(str(entry.id)).get("name", "")), &"StrongLabel"))
	info.add_child(heading)
	var armed := GameState.now() < _cancel_armed_until
	var call_back := UiKit.soft("Toque de novo para chamar" if armed else "Chamar de volta", func() -> void:
		if GameState.now() < _cancel_armed_until:
			_cancel_armed_until = 0.0
			GameState.cancel_walk()
			Events.toast_requested.emit("Tiro voltou para casa")
		else:
			_cancel_armed_until = GameState.now() + 4.0
			Events.toast_requested.emit("Sem prêmio se voltar agora. Toque de novo."), null, true)
	call_back.name = "CancelWalk"
	info.add_child(call_back)
	strip.add_child(info)
	return strip


## O Tiro já voltou: a bagagem espera. Guardar o que cabe é uma ação à parte; o que sobra continua aqui.
static func _baggage_slot(strip: HBoxContainer) -> Control:
	var view := GameState.walk_result_view()
	var dot := UiKit.slot_dot(SlotDot.READY, UiKit.ui_icon("action_walk"), 1.0, "Voltou!", Palette.GO_INK)
	dot.name = "WalkSlot"
	strip.add_child(dot)
	var info := UiKit.vbox(6)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var heading := UiKit.hbox(8)
	heading.add_child(_postcard(str(view.get("postcard", "")), Vector2(64, 40)))
	heading.add_child(UiKit.fill_label(str(view.get("name", "")), &"StrongLabel"))
	info.add_child(heading)
	var chips := UiKit.flow(4)
	chips.name = "BaggageChips"
	var left: Dictionary = GameState.walk_state.baggage_left()
	for item_id: String in left:
		var chip := UiKit.chip(Database.item_icon(item_id), "×%d" % int(left[item_id]))
		chip.name = "Baggage_" + item_id
		chips.add_child(chip)
	info.add_child(chips)
	var error := GameState.walk_baggage_error()
	if error == "":
		var store := UiKit.primary("Guardar achados", func() -> void: GameState.claim_walk_baggage())
		store.name = "CollectWalk"
		info.add_child(store)
		var hint := GameState.walk_baggage_hint()
		if hint != "":
			info.add_child(UiKit.label(hint, &"SmallLabel", Palette.INK_SOFT))
	else:
		var lock := UiKit.lock_hint(error)
		lock.name = "BaggageBlocked"
		info.add_child(lock)
		var depot := GameState.walk_baggage_depot()
		if depot != "":
			var data: Dictionary = Database.progression.storage[depot]
			var go := UiKit.soft("Abrir " + GameState.storage_name(depot), func() -> void:
				Events.sheet_close_requested.emit()
				Events.world_requested.emit(str(data.get("world", "house")), str(data.get("place", ""))), null, true)
			go.name = "GoDepot"
			info.add_child(go)
	strip.add_child(info)
	return strip


static func _walk_card(parent: VBoxContainer, id: String, data: Dictionary, locked: bool) -> void:
	var body := UiKit.card(parent)
	body.get_parent().name = "WalkCard_" + id
	if locked:
		body.get_parent().modulate.a = 0.6
	var top := UiKit.hbox(10)
	top.add_child(_postcard(GameState.walk_postcard(id), Vector2(64, 40)))
	var info := UiKit.vbox(4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UiKit.label(str(data.name), &"StrongLabel"))
	var details := UiKit.flow()
	if locked:
		details.add_child(UiKit.lock_icon())
		for chip: Control in _walk_requirement_chips(data.get("requirements", {})):
			details.add_child(chip)
	else:
		details.add_child(UiKit.chip(UiKit.ctl_icon("clock"), TimeText.short(int(data.seconds))))
		details.add_child(UiKit.chip(Database.need_icon("energy"), str(int(data.get("energy", 0)))))
	info.add_child(details)
	top.add_child(info)
	body.add_child(top)
	if locked:
		# Bloqueado: cadeado + requisitos acima; o "?" leva ao Como fazer (nada de botão cinza mudo).
		var actions := UiKit.hbox(8)
		actions.alignment = BoxContainer.ALIGNMENT_END
		actions.add_child(UiKit.ctl_button("help", TaskHelp.open.bind("walk", id), 40, "soft"))
		body.add_child(actions)
		return
	var go := UiKit.small_go("Passear", func() -> void:
		var error := GameState.start_walk(id)
		if error != "":
			Events.toast_requested.emit(error)
		else:
			Events.sheet_close_requested.emit())
	go.name = "StartWalk_" + id
	var error := GameState.walk_error(id)
	var row := UiKit.hbox(8)
	var finds := walk_exclusives(id, 32)
	finds.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(finds)
	if error == "":
		row.add_child(go)
	else:
		go.free()
	body.add_child(row)
	if error != "":
		var hint := UiKit.lock_hint(error, TaskHelp.open.bind("walk", id), Database.need_icon("energy") if float(GameState.dog.needs.energy) < int(data.get("energy", 0)) else null)
		hint.name = "Locked_StartWalk_" + id
		hint.set_meta("reason", error)
		body.add_child(hint)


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


## Faixa "Pode achar:" do passeio (a mesma da folha de Passeios): pratinhos coloridos, sem silhueta preta.
static func walk_exclusives(id: String, _px: int = 32) -> Control:
	return WalksUi._strip(WalksUi._finds(id))


static func _silhouette(picture: Control) -> void:
	picture.modulate = Color(0.4, 0.33, 0.28)


## Diário de passeios (madeira ilustrada): um bloco por passeio (silhueta e requisitos enquanto bloqueado).
static func walk_diary() -> Control:
	return ProjectUi.wood_sheet(SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		box.add_theme_constant_override("separation", 10)
		var legendary: Dictionary = Database.walks.get("legendary", {})
		if not legendary.is_empty() and GameState.progress.feature_unlocked("legendary_walks"):
			var card := StepCardUi.inner_card(box, "LegendaryCard")
			var title := StepCardUi.wood("Conjunto de esponjinha · LENDÁRIO", 17)
			title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			card.add_child(title)
			var pieces := HFlowContainer.new()
			pieces.add_theme_constant_override("h_separation", 6)
			pieces.add_theme_constant_override("v_separation", 4)
			for id: String in legendary.get("collections", []):
				var owned := GameState.progress.collection.has(id)
				pieces.add_child(StepCardUi.wood_chip(Database.item_icon(id), Database.item_name(id) if owned else "?", "have" if owned else ""))
			card.add_child(pieces)
			var error := GameState.requirement_error(legendary.get("requirements", {}))
			var complete: bool = legendary.get("collections", []).all(func(id: String) -> bool: return GameState.progress.collection.has(id))
			var note := StepCardUi.wood("Conjunto completo!" if complete else (error if error != "" else "Lendário em até %d voltas" % maxi(1, int(legendary.pity) - int(GameState.walk_state.pity.get("legendary", 0)))), 14, Color(Palette.WOOD_INK, 0.85))
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			card.add_child(note)
		for id: String in Database.walks.get("walks", {}):
			var data: Dictionary = Database.walks.walks[id]
			if bool(data.get("hidden_list", false)):
				continue
			var locked := GameState.walk_lock_error(id) != ""
			var rare := str(data.get("loot", {}).get("rare", {}).get("collection", ""))
			var found := rare != "" and GameState.progress.collection.has(rare)
			var body := StepCardUi.inner_card(box, "Diary_" + id)
			var top := UiKit.hbox(10)
			top.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var picture := _postcard(GameState.walk_postcard(id), Vector2(128, 80))
			if locked:
				_silhouette(picture)
			top.add_child(picture)
			var info := UiKit.vbox(4)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			info.add_child(StepCardUi.wood("???" if locked else str(data.name), 18))
			if locked:
				var chips := HFlowContainer.new()
				chips.add_theme_constant_override("h_separation", 6)
				chips.add_theme_constant_override("v_separation", 4)
				var lock := UiKit.ctl("lock", 20, Palette.WOOD_INK)
				chips.add_child(lock)
				for chip: Control in _walk_requirement_chips(data.get("requirements", {})):
					chips.add_child(chip)
				info.add_child(chips)
			else:
				var visits := StepCardUi.wood_chip(UiKit.ui_icon("action_walk"), "×%d" % GameState.progress.stat("walk:" + id))
				visits.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				info.add_child(visits)
			top.add_child(info)
			body.add_child(top)
			if locked:
				continue
			body.add_child(walk_exclusives(id, 32))
			if rare != "":
				var left := GameState.walk_pity_left(id)
				var note := StepCardUi.wood("Raro encontrado ✓" if found else "Raro garantido em até %d passeios" % left, 14, Palette.GO_INK if found else Color(Palette.WOOD_INK, 0.85))
				note.name = "Pity"
				note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				body.add_child(note)))


static func _walk_requirement_chips(requirements: Dictionary) -> Array[Control]:
	var chips: Array[Control] = []
	for key: String in requirements.get("stats", {}):
		var label := "%d/%d" % [mini(GameState.progress.stat(key), int(requirements.stats[key])), int(requirements.stats[key])]
		chips.append(UiKit.chip(UiKit.ui_icon("action_walk"), label + " passeios" if key == "walk" else label))
	for upgrade: String in requirements.get("owned", []):
		var built: Dictionary = Database.progression.upgrades.get(upgrade, {})
		chips.append(UiKit.chip(UiKit.ui_icon(str(built.get("icon", "tab_map"))), str(built.get("name", upgrade)).trim_prefix("Desbloquear ")))
	if requirements.has("hours"):
		chips.append(UiKit.chip(UiKit.ctl_icon("clock"), "%dh" % int(requirements.hours[0])))
	if requirements.has("quests") and not requirements.has("stats"):
		chips.append(UiKit.chip(UiKit.ui_icon("tab_tasks"), "Missão"))
	return chips


static func _postcard(path: String, size: Vector2) -> TextureRect:
	var rect := UiKit.icon(WalkResult.postcard_texture(path), 0)
	rect.custom_minimum_size = size
	rect.texture_filter = UiKit.filter_for(rect.texture)
	return rect


static func _center(control: Control) -> Control:
	if control is Label:
		(control as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		control.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return control


# --- Atributos e coleção --------------------------------------------------------------

static func skills_panel() -> Control:
	return GrowthUi.panel()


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


## Compras do quiosque (madeira ilustrada); a costura tem acesso próprio e usa StationTray.
static func petshop_panel() -> Control:
	return ProjectUi.wood_sheet(SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		box.add_theme_constant_override("separation", 10)
		# Cartões de 2 colunas: figura no pratinho, nome, preço em pílula e uma ação calma de madeira.
		var grid := GridContainer.new()
		grid.name = "ShopGrid"
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		box.add_child(grid)
		for id: String in Database.collections:
			var data: Dictionary = Database.collections[id]
			if data.get("shop", "") != "petshop":
				continue
			var own := GameState.progress.collection.has(id)
			var blocked := (GameState.equip_error(id) if own else GameState.buy_cosmetic_error(id)) != ""
			var card := _shop_card(grid, "ShopCard_" + id, Database.item_icon(id), str(data.name), blocked and not own)
			var act := func() -> void:
				var error := GameState.equip(id) if own else GameState.buy_cosmetic(id)
				if error != "":
					Events.toast_requested.emit(error)
			var button: Button
			if own:
				button = WelcomeSheet._button("Vestir", false, 112.0, "Wear_" + id, act)
			else:
				card.add_child(_price_tag(int(data.price)))
				button = WelcomeSheet._button("Comprar", false, 112.0, "Buy_" + id, act)
			var reason := GameState.equip_error(id) if own else GameState.buy_cosmetic_error(id)
			card.add_child(ProjectUi.action_or_note(button, reason, TaskHelp.open.bind("item", id), UiKit.ui_icon("coin") if not own and GameState.coins < int(data.price) else null))
		for id: String in Database.progression.get("shop_items", {}):
			var data: Dictionary = Database.progression.shop_items[id]
			if data.get("shop", "") != "petshop":
				continue
			var blocked := GameState.buy_shop_item_error(id) != ""
			var first_item := str(data.items.keys()[0])
			var card := _shop_card(grid, "ShopCard_" + id, Database.item_icon(first_item), str(data.name), blocked)
			var chips := ProjectUi.reward_chips({"items": data.items})
			chips.alignment = FlowContainer.ALIGNMENT_CENTER
			card.add_child(chips)
			card.add_child(_price_tag(int(data.price)))
			var button := WelcomeSheet._button("Comprar", false, 112.0, "Buy_" + id, func() -> void:
				var error := GameState.buy_shop_item(id)
				if error != "":
					Events.toast_requested.emit(error))
			card.add_child(ProjectUi.action_or_note(button, GameState.buy_shop_item_error(id), TaskHelp.open.bind("item", first_item), UiKit.ui_icon("coin") if GameState.coins < int(data.price) else null))
		if not GameState.has_upgrade("walk_bag"):
			box.add_child(purchase("walk_bag"))
	))


## Preço em pílula de madeira (moeda + valor), vermelha se faltam moedas.
static func _price_tag(price: int) -> Control:
	var chip := StepCardUi.wood_chip(UiKit.ui_icon("coin"), str(price), "missing" if GameState.coins < price else "")
	chip.name = "Price"
	chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return chip


## Cartão de loja de uma coluna da grade: pratinho com a figura + nome; o chamador acrescenta chips e a ação.
## `dim` apaga figura e nome (indisponível); o motivo vem num botão bloqueado de madeira, nunca num botão cinza mudo.
static func _shop_card(grid: GridContainer, card_name: String, texture: Texture2D, title: String, dim: bool) -> VBoxContainer:
	var card := MissionUi.card("card", Vector4i(8, 10, 8, 10), card_name, 10)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var body := UiKit.vbox(6)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MissionUi.body(card).add_child(body)
	var plate := HelpUi._plate(texture, "", 76.0, 64.0, "ShopPicture")
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	plate.modulate.a = 0.55 if dim else 1.0
	body.add_child(plate)
	var name_label := StepCardUi.wood(title, 16)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.modulate.a = 0.55 if dim else 1.0
	body.add_child(name_label)
	grid.add_child(card)
	return body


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


static func quest_goal_strip(goal: Dictionary) -> Control:
	var strip := PanelContainer.new()
	var style := UiKit.surface(Palette.PAPER, 16)
	style.set_content_margin_all(8)
	strip.add_theme_stylebox_override("panel", style)
	var row := goal_row(goal, GameState.goal_value(goal), 32)
	for bar_control: ProgressBar in row.find_children("*", "ProgressBar", true, false):
		bar_control.add_theme_stylebox_override("fill", UiKit.surface(Palette.SKY, 4))
	strip.add_child(row)
	return strip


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
		var badge := UiKit.alert_badge()
		badge.name = "ReadyDot"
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
		var photo := UiKit.icon(load(str(phase.art.portrait)), px)
		photo.name = "GrowthGoalPhoto"
		if str(phase.body) != "puppy":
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
