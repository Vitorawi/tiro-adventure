extends PanelContainer
## Missões no padrão v2 (o mesmo do Caderninho e do Crescimento): moldura do fogão com a placa "Missões", abas segmentadas
## História · Pessoas · Diárias logo abaixo da placa e cartões creme. Cada grupo segue a mesma leitura, de cima para baixo:
## quem pede (retrato + fala) → o que fazer (um cartão por passo: ícone, texto, barra, n/m e o Ir) → o prêmio (Pegar).
## A geometria vem só do tamanho da tela e do topo da barra de abas (`CookV2.shell_geo`): nada é medido depois do layout.
var _group := "story"
var _line := ""
var _routine := ""
var _content: Control
var _ready_routines: Array[Dictionary] = []
var _ready_characters: Array[String] = []
var _seen_quests: Array[String] = []
var _claim_all: Button
var _animate_detail := ""
var _shell: Control
var _tabs_holder: Control
var _tabs: Control
var _tabs_sig := ""
var _tab_locks := {}
var _geo: CookV2.Geo
var _geo_key := ""

const TABS_H := 36.0      # altura do segmentado (o toque cresce até 44)
const TABS_GAP := 10.0    # do segmentado até a lista
const ICON := 40.0        # quadradinho do ícone de cada passo
const GO_W := 68.0        # botão Ir/Pegar dos cartões
const INK := Palette.WOOD_INK
const SOFT := CookV2.INK_SOFT
const DONE_TINT := Color(0.90, 1.0, 0.90)
const READY_TINT := Color(1.0, 0.93, 0.70)
const BUBBLE := Color8(255, 251, 241)


func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var backdrop := Control.new()
	backdrop.name = "MissionBackdrop"
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	move_child(backdrop, 0)
	BagUi.frame(backdrop, "frame", Vector4(14, 150, 14, 77), "Frame")
	_shell = Control.new()
	_shell.name = "MissionFrame"
	_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shell.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_shell)
	move_child(_shell, 1)
	_tabs_holder = Control.new()
	_tabs_holder.name = "MissionTabs"
	_tabs_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tabs_holder.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_tabs_holder)
	(%Scroll as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_content = SheetBuilder.LiveBox.new(_build)
	%Holder.add_child(_content)
	visibility_changed.connect(_visibility_changed)
	resized.connect(_layout)
	_layout.call_deferred()


# --- Casca ---------------------------------------------------------------------------------------

## Moldura (só quando a geometria muda), segmentado e as margens da lista.
func _layout() -> void:
	if not is_inside_tree() or size.x <= 0.0:
		return
	_watch_bar()
	if _geo_key != "" and not is_visible_in_tree():
		return  # escondida: refaz ao aparecer
	# A geometria parte do tamanho do PAI: o do próprio nó cresce com o conteúdo e, em tela larga e baixa, as margens
	# (calculadas a partir dele) realimentavam esse crescimento até travar.
	var base := (get_parent() as Control).size if get_parent() is Control and (get_parent() as Control).size.x > 0.0 else size
	var g := CookV2.shell_geo(self, false, base)
	if g.key != _geo_key:
		_geo_key = g.key
		_geo = g
		for child: Node in _shell.get_children():
			_shell.remove_child(child)
			child.queue_free()
		CookV2.build_frame(_shell, g, "Missões")
	var top := g.cream_top + 6.0 + TABS_H + TABS_GAP
	var margins := {
		"margin_left": roundi(g.ix0),
		"margin_right": roundi(base.x - g.ix1),
		"margin_top": roundi(top),
		"margin_bottom": roundi(base.y - (g.cream_bot - 6.0)),
	}
	for key: String in margins:
		if $Margin.get_theme_constant(key) != int(margins[key]):
			$Margin.add_theme_constant_override(key, int(margins[key]))
	_place_tabs()


## A barra de abas da casca pode mudar de altura (Texto maior): refaz a geometria junto.
func _watch_bar() -> void:
	var bar := get_tree().root.find_child("TabBarArt", true, false) as Control
	if bar != null and not bar.resized.is_connected(_layout):
		bar.resized.connect(_layout)


func _place_tabs() -> void:
	if _geo == null or _tabs == null or not is_instance_valid(_tabs):
		return
	if _tabs.get_meta("geo_key", "") != _geo_key:
		_tabs_sig = ""  # a largura mudou: refaz no próximo `_update_groups`
		_content.call("refresh")


func _visibility_changed() -> void:
	if not is_visible_in_tree(): _mark_people_seen()
	else: _layout()
	sync_hud()


func _mark_people_seen() -> void:
	if _seen_quests.is_empty(): return
	var keys: Array[String] = _seen_quests.duplicate()
	_seen_quests.clear()
	GameState.mark_seen(keys)


func _build(box: VBoxContainer) -> void:
	box.add_theme_constant_override("separation", 10)
	_ready_routines.clear()
	_ready_characters.clear()
	var characters := _character_quests()
	for ids: Array in characters.values():
		for id: String in ids:
			if GameState.quest_error(id) == "": _ready_characters.append(id)
	if GameState.progress.chapter_index() <= GameState.week_last_chapter():
		# Semana: Diárias mostram o "Hoje", o desafio da vovó e o próximo passo das linhas.
		_update_groups(characters)
		if _group == "characters":
			_add_claim_all(box)
			_characters(box, characters)
		elif _group == "timed":
			_week_dailies(box)
		else:
			_story_card(box)
		sync_hud()
		return
	for kind: String in ["daily", "weekly"]:
		for id: String in GameState.routine_ids(kind):
			if GameState.routine_error(kind, id) == "": _ready_routines.append({"kind": kind, "id": id})
	_update_groups(characters)
	_add_claim_all(box)
	match _group:
		"story": _story_card(box)
		"characters": _characters(box, characters)
		"timed":
			_routines(box, "daily")
			_routines(box, "weekly")
	sync_hud()


## Abas sempre as três (o topo é igual em todos os grupos); as fechadas mostram cadeado e explicam no toque.
func _update_groups(characters: Dictionary) -> void:
	if _group == "characters" and characters.is_empty(): _group = "story"
	var in_week := GameState.progress.chapter_index() <= GameState.week_last_chapter()
	if _group == "timed" and not in_week and not GameState.routines_unlocked("daily"): _group = "story"
	var current := GameState.progress.current_main_quest()
	var entries: Array[Dictionary] = [{"id": "story", "text": "História", "alert": current != "" and GameState.quest_error(current) == ""}]
	entries.append({"id": "characters", "text": "Pessoas", "alert": not _ready_characters.is_empty(),
		"locked": "" if not characters.is_empty() else "Pessoas libera quando alguém da vila te pedir ajuda"})
	entries.append({"id": "timed", "text": "Diárias", "alert": not _ready_routines.is_empty(),
		"locked": "" if in_week or GameState.routines_unlocked("daily") else "Diárias liberam mais adiante na história"})
	if _geo == null:
		return
	var sig := _group + "|" + _geo_key
	for entry: Dictionary in entries: sig += "|%s:%s:%s" % [entry.id, entry.alert, entry.get("locked", "")]
	if sig == _tabs_sig and _tabs != null and is_instance_valid(_tabs): return
	_tabs_sig = sig
	if _tabs != null and is_instance_valid(_tabs):
		_tabs_holder.remove_child(_tabs)
		_tabs.queue_free()
	_tab_locks.clear()
	for entry: Dictionary in entries:
		_tab_locks[entry.id] = str(entry.get("locked", ""))
	# Caixa externa de 44 px (o toque das abas cabe inteiro nela); o segmentado de 36 fica no meio.
	var pad := (ShopV2.TAP - TABS_H) / 2.0
	_tabs = Control.new()
	_tabs.name = "GroupTabs"
	_tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tabs.position = Vector2(_geo.ix0, _geo.cream_top + 6.0 - pad)
	_tabs.size = Vector2(_geo.iw, ShopV2.TAP)
	_tabs.set_meta("geo_key", _geo_key)
	_tabs_holder.add_child(_tabs)
	var plain: Array[Dictionary] = []
	for entry: Dictionary in entries:
		var copy := entry.duplicate()
		copy.alert = false
		plain.append(copy)
	var rect := Rect2(0, pad, _geo.iw, TABS_H)
	ShopV2.segmented(_tabs, rect, plain, _group, _pick_tab)
	var seg := rect.size.x / float(entries.size())
	for index in entries.size():
		var button := _tabs.find_child("NotebookTab_" + str(entries[index].id), true, false) as Control
		var face := button.get_node("Face") as Control
		if bool(entries[index].alert):
			ShopV2.alert_badge(face, Vector2(seg - 12.0, 6.0), 16.0)  # dentro do botão: o selo vai junto com a aba
		if str(_tab_locks[entries[index].id]) == "": continue
		var label := face.get_node("Text") as Label
		label.modulate = Color(1, 1, 1, 0.55)
		var width := FrameCard.text_w(label.text, 14)
		ShopV2.lock_icon(face, Vector2(seg / 2.0 - width / 2.0 - 10.0, TABS_H / 2.0), 16.0, 0.8)


func _pick_tab(id: String) -> void:
	var reason := str(_tab_locks.get(id, ""))
	if reason != "":
		Events.toast_requested.emit(reason)
		return
	choose_group(id)


## A casca chama depois de trocar a tela, liberando o espaço dos anéis do Tiro.
func sync_hud() -> void:
	var host := get_tree().root.find_child("Main", true, false)
	if not host: return
	var hud := host.find_child("TopBar", true, false) as Hud
	if is_visible_in_tree(): hud.set_row2_right(null)


## "Pegar tudo" no topo da lista, à direita.
func _add_claim_all(box: VBoxContainer) -> void:
	var count := _ready_routines.size() if _group == "timed" else (_ready_characters.size() if _group == "characters" else 0)
	if count < 2: return
	_claim_all = UiKit.small_go("Pegar tudo (%d)" % count, func() -> void:
		if _group == "timed": ProgressionUi.claim_routine_rows(_content, _ready_routines.duplicate())
		else: _claim_characters(_ready_characters.duplicate()))
	_claim_all.name = "ClaimAllRoutines" if _group == "timed" else "ClaimAllCharacters"
	_claim_all.size_flags_horizontal = Control.SIZE_SHRINK_END
	box.add_child(_claim_all)


func choose_group(id: String) -> void:
	if _group == "characters" and id != _group: _mark_people_seen()
	_group = id
	%Scroll.scroll_vertical = 0
	_content.call("refresh")


func choose_routine(kind: String) -> void:
	if GameState.progress.chapter_index() <= GameState.week_last_chapter():
		PetNotebook.open("missions")
		return
	if _group != "timed": choose_group("timed")
	_scroll_routine.call_deferred(kind)


func _scroll_routine(kind: String) -> void:
	var section := _content.find_child("Routines_" + kind, true, false) as Control
	if section: %Scroll.ensure_control_visible(section)


func choose_routine_detail(kind: String, id: String) -> void:
	var key := kind + "_" + id
	_routine = "" if _routine == key else key
	_content.call("refresh")


func _character_quests() -> Dictionary:
	var groups := {}
	for line: String in GameState.progress.lines():
		var id := GameState.progress.current_line_quest(line)
		if id == "": continue
		var npc := str(Database.quests[id].get("npc", ""))
		if not groups.has(npc): groups[npc] = []
		groups[npc].append(id)
	return groups


func choose_character(npc: String) -> void:
	var ids: Array = _character_quests().get(npc, [])
	if not ids.is_empty(): choose_line(str(Database.quests[ids[0]].line))


func choose_line(line: String) -> void:
	_line = "" if _line == line else line
	_animate_detail = _line
	_content.call("refresh")


func _claim_characters(ids: Array[String]) -> void:
	if _content.get_meta("ui_animating", false): return
	_content.set_meta("ui_animating", true)
	for id: String in ids:
		if GameState.quest_error(id) != "": continue
		var row := _content.find_child("LineCard_" + str(Database.quests[id].line), true, false) as Control
		ProgressionUi.claim_quest_fx(id, row.get_global_rect().get_center() if row else get_global_rect().get_center())
		if row: Motion.pop_out(row, false)
		if not Motion.reduced: await get_tree().create_timer(0.08).timeout
	_content.set_meta("ui_animating", false)
	_content.call("refresh")


# --- Peças --------------------------------------------------------------------------------------

func _txt(value: String, px: int, color: Color = INK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var label := MissionUi.text(value, px, color, 0, align)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(40, 0)
	return label


## Título pequeno de seção ("O que fazer", "Prêmio") com um ícone, solto sobre o creme.
func _section(value: String, icon: String = "") -> Control:
	var row := UiKit.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(2, 0)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(pad)
	if icon != "":
		var mark := UiKit.ctl(icon, 16, SOFT)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(mark)
	row.add_child(_txt(value, 14, SOFT))
	return row


func _card(node_name: String, pad: Vector4i = Vector4i(12, 10, 12, 10)) -> PanelContainer:
	return MissionUi.card("card", pad, node_name, 10)


func _tint(card: Control, color: Color) -> void:
	card.get_node("Art/Frame").self_modulate = color


## Pílula clarinha (fundo de papel) com ícone e texto: "+15" de moeda, relógio "4h", etc.
func _chip(icon: Texture2D, value: String, node_name: String = "", gold: bool = true) -> Control:
	var chip := PanelContainer.new()
	if node_name != "":
		chip.name = node_name
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := UiKit.surface(Color8(255, 236, 180) if gold else Palette.WOOD_INSET, 12)
	style.content_margin_left = 4
	style.content_margin_right = 8
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	chip.add_theme_stylebox_override("panel", style)
	var inner := UiKit.hbox(3)
	chip.add_child(inner)
	if icon != null:
		var pixel := icon.get_width() <= 32
		var picture := UiKit.icon(icon, icon.get_width() if pixel else 22)
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pixel else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		inner.add_child(picture)
	var label := _txt(value, 14)
	label.name = "Amount"
	label.custom_minimum_size = Vector2(FrameCard.text_w(value, 14) + 4.0, 0)
	inner.add_child(label)
	return chip


## Ícone do passo num quadradinho bege (o crescimento mostra a silhueta da fase).
func _goal_icon(goal: Dictionary, value: int) -> Control:
	if str(goal.get("type", "")) == "growth":
		var holder := MissionUi.tile(null, "", "", Vector2(ICON, ICON))
		(holder.get_child(1) as CenterContainer).add_child(ProgressionUi._growth_silhouette(goal, value, 34))
		return holder
	return MissionUi.tile(ProgressionUi.goal_icon(goal), "", "", Vector2(ICON, ICON))


## Botão laranja do cartão (Ir/Pegar/Como fazer): o toque não sobe para o cartão.
func _go(caption: String, node_name: String, action: Callable) -> Button:
	var short := caption.length() <= 5
	var width := 56.0 if caption == "Ir" else GO_W
	var button := MissionUi.button("go", caption, action, width if short else 80.0, 16 if short else 12)
	button.name = node_name
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return button


## Check verde de passo feito: plano, sem toque.
func _done_mark(node_name: String) -> Control:
	var done := Control.new()
	done.name = node_name
	done.custom_minimum_size = Vector2(40, 30)
	done.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	done.mouse_filter = Control.MOUSE_FILTER_IGNORE
	done.focus_mode = Control.FOCUS_NONE
	var mark := UiKit.ctl("check", 26, Palette.GO)
	done.add_child(mark)
	mark.position = Vector2(7, 2)
	return done


## Cartão de um passo (baixo, ~60 px): ícone 40 à esquerda; no meio o texto inteiro e a barra com "n/m"; à direita o Ir laranja
## (`go_name`; vazio = sem botão) ou o check verde. Passo feito fica com o papel esverdeado.
func _goal_card(id: String, i: int, prefix: String, go_name: String) -> Control:
	var goal: Dictionary = Database.quests[id].goals[i]
	var target := int(goal.get("target", 1))
	var value := mini(GameState.goal_value(goal), target)
	var complete := value >= target
	var step := _card(prefix + str(i), Vector4i(8, 7, 8, 7))
	if complete:
		_tint(step, DONE_TINT)
	var row := UiKit.hbox(8)
	MissionUi.body(step).add_child(row)
	row.add_child(_goal_icon(goal, value))
	var column := UiKit.vbox(4)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(column)
	var words := _txt(str(goal.get("label", "")), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	words.name = "StepText"
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(words)
	var meter := UiKit.hbox(6)
	column.add_child(meter)
	var bar := MissionUi.bar(float(value) / maxf(1.0, target), "", 10.0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meter.add_child(bar)
	if not complete:
		var count := _txt("%d/%d" % [value, target], 13, SOFT, HORIZONTAL_ALIGNMENT_RIGHT)
		count.name = "StepPill_%d" % i
		count.custom_minimum_size = Vector2(28, 0)
		meter.add_child(count)
	if complete:
		row.add_child(_done_mark("StepDone_%d" % i))
	elif go_name != "":
		var place := Places.quest_target(id, goal) if prefix == "StoryGoal_" else Places.goal_target(goal)
		var direct := {} if not place.is_empty() else _direct_help(goal)
		row.add_child(_go("Ir" if not (place.is_empty() and direct.is_empty()) else "Como fazer", go_name, func() -> void:
			if not place.is_empty(): Places.go(place)
			elif not direct.is_empty(): TaskHelp._go(direct)
			else: TaskHelp.open("quest", id)))
	return step


## A ajuda deste passo tem um único caminho (sem ingredientes ou etapas antes)? Então o botão já vai direto,
## sem abrir o "Como fazer" só para mostrar outro "Ir". Vazio = precisa da ajuda completa.
func _direct_help(goal: Dictionary) -> Dictionary:
	var help: Dictionary = TaskHelp._goal(goal, [] as Array[String])
	# Guia de comida, cuidados, "onde conseguir" ou algo que ainda falta: a ajuda mostra mais que um Ir.
	for part: String in ["food_guide", "steps", "source_text", "next_target"]:
		if help.has(part):
			return {}
	for need: Dictionary in help.get("ingredients", help.get("needs", [])):
		if int(need.get("have", 0)) < int(need.get("amount", 1)):
			return {}
	var target: Dictionary = help.get("target", {})
	if target.is_empty() or str(target.get("screen", "")) == "tasks":
		return {}
	return target


## Passos da missão na ordem de leitura: por fazer primeiro (o primeiro leva `QuestGo_<id>`, os outros `GoalGo_<i>`), feitos depois.
func _goal_cards(host: Container, id: String, prefix: String) -> void:
	var quest: Dictionary = Database.quests[id]
	var pending: Array[int] = []
	var finished: Array[int] = []
	for i in quest.goals.size():
		var goal: Dictionary = quest.goals[i]
		if GameState.goal_value(goal) >= int(goal.get("target", 1)): finished.append(i)
		else: pending.append(i)
	for i: int in pending:
		host.add_child(_goal_card(id, i, prefix, ("QuestGo_" + id) if i == pending[0] else "GoalGo_%d" % i))
	for i: int in finished:
		host.add_child(_goal_card(id, i, prefix, ""))


## Chips de prêmio (moedas, itens e coleções que ainda não tem).
func _prize_entries(id: String) -> Array[Dictionary]:
	var gains: Dictionary = Database.quests[id].get("rewards", {})
	var entries: Array[Dictionary] = []
	if int(gains.get("coins", 0)) > 0:
		entries.append({"icon": StepCardUi.tex("coin"), "amount": "+%d" % int(gains.coins), "name": "Prize_coins"})
	for item: String in gains.get("items", {}):
		entries.append({"icon": Database.item_icon(item), "amount": "+%d" % int(gains.items[item]), "name": "Prize_" + item})
	for collection: String in gains.get("collections", []):
		if not GameState.progress.collection.has(collection):
			entries.append({"icon": UiKit.ui_icon("item_accessory_set"), "amount": "+1", "name": "Prize_" + collection})
	return entries


# --- História ------------------------------------------------------------------------------------

## A tela inteira cabe sem rolar na maioria dos passos: um cartão com o capítulo e quem pede (a fala inteira), "O que fazer"
## com um cartão baixo por passo e, embaixo, uma linha discreta com o prêmio. Pronta, essa linha vira um cartão dourado com Pegar.
func _story_card(box: VBoxContainer) -> void:
	var index := GameState.progress.chapter_index()
	var current := GameState.progress.current_main_quest()
	var displayed := GameState.progress.displayed_main_quest()
	var card := UiKit.vbox(8)
	card.name = "StoryCard"
	box.add_child(card)
	if index > Database.progression.chapters.size():
		_story_done(card)
		return
	var head := _chapter_strip(index, current)
	card.add_child(head)
	if displayed != "":
		MissionUi.body(head).get_child(0).add_child(_story_hero(displayed))
		if str(Database.quests[current].get("shared_with", "")) != "":
			var guidance := _txt("A história segue com " + str(Database.npcs.get(str(Database.quests[displayed].npc), {}).get("name", "")), 13, SOFT, HORIZONTAL_ALIGNMENT_CENTER, true)
			guidance.name = "SharedQuestGuidance"
			card.add_child(guidance)
		card.add_child(_section("O que fazer", "list"))
		var steps := UiKit.vbox(6)
		steps.name = "StorySteps"
		card.add_child(steps)
		_goal_cards(steps, displayed, "StoryGoal_")
		_story_rewards(card, displayed)
	var full := MissionUi.link("História completa ›", func() -> void: MissionUi.story_book())
	full.name = "StoryFull"
	card.add_child(full)


## Cartão do topo: "Capítulo N" + "Passo Y de Z" numa linha, o nome do capítulo, a trilha com um tracinho por passo (feitos
## verdes, o da vez mel, os próximos apagados) e, embaixo, quem pede (`_story_hero`). Ordem real das peças da trilha: um passo
## pode ser feito fora de ordem por `shared_with`.
func _chapter_strip(index: int, current: String) -> Control:
	var ids := GameState.progress.main_quests(index)
	var ordered: Array[String] = []
	var rest: Array[String] = []
	for id: String in ids:
		if GameState.progress.claimed_quests.has(id): ordered.append(id)
		elif id != current: rest.append(id)
	var done := ordered.size()
	if current != "" and ids.has(current): ordered.append(current)
	ordered.append_array(rest)
	var header := _card("ChapterStrip", Vector4i(12, 8, 12, 10))
	var column := UiKit.vbox(6)
	MissionUi.body(header).add_child(column)
	var names := UiKit.vbox(0)
	names.name = "ChapterPlaque"
	column.add_child(names)
	var row := UiKit.hbox(8)
	names.add_child(row)
	var number := _txt("Capítulo %d" % index, 13, SOFT)
	number.name = "ChapterNumber"
	number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(number)
	var caption := _txt("Passo %d de %d" % [mini(done + 1, maxi(1, ids.size())), ids.size()], 13, SOFT, HORIZONTAL_ALIGNMENT_RIGHT)
	caption.name = "ChapterStepCaption"
	row.add_child(caption)
	var title := _txt(str(GameState.current_chapter().get("name", "")), 18, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.name = "ChapterTitle"
	names.add_child(title)
	var track := UiKit.hbox(4)
	track.name = "ChapterTrack"
	column.add_child(track)
	for i in ordered.size():
		var id := ordered[i]
		var piece := Panel.new()
		piece.name = "ChapterStep_" + id
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		piece.custom_minimum_size = Vector2(4, 6)
		piece.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var color := Palette.GO if i < done else (Palette.HONEY if id == current else Palette.WOOD_INSET)
		piece.add_theme_stylebox_override("panel", UiKit.surface(color, 3))
		track.add_child(piece)
	return header


## História toda concluída: o cartão diz onde estamos; só o Álbum é botão, a história completa é um link.
func _story_done(card: VBoxContainer) -> void:
	var done := _card("StoryDone")
	var heading := UiKit.hbox(8)
	var title := _txt("Nosso lugar no mundo", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	heading.add_child(UiKit.ctl("check", 24, Palette.GO))
	MissionUi.body(done).add_child(heading)
	card.add_child(done)
	var album := MissionUi.button("go", "Álbum", func() -> void: AlbumScreen.open())
	album.name = "StoryAlbum"
	card.add_child(album)
	var full := MissionUi.link("História completa ›", func() -> void: MissionUi.story_book())
	full.name = "StoryFull"
	card.add_child(full)


## Quem pede (dentro do cartão do capítulo): retrato 48, o nome (mel) com o "?" e, ao lado, a fala INTEIRA num balão claro.
func _story_hero(id: String) -> Control:
	var quest: Dictionary = Database.quests[id]
	var hero := UiKit.hbox(8)
	hero.name = "StoryHero"
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var side := UiKit.vbox(2)
	side.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hero.add_child(side)
	var picture := MissionUi.portrait(ProgressionUi.npc_portrait(str(quest.get("npc", ""))), 52.0)
	side.add_child(picture)
	var bubble := PanelContainer.new()
	bubble.name = "StoryBubble"
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := UiKit.surface(BUBBLE, 12)
	style.border_color = CookV2.LINE
	style.set_border_width_all(1)
	style.content_margin_left = 10
	style.content_margin_right = 6
	style.content_margin_top = 4
	style.content_margin_bottom = 6
	bubble.add_theme_stylebox_override("panel", style)
	hero.add_child(bubble)
	var words := UiKit.vbox(0)
	bubble.add_child(words)
	var head := UiKit.hbox(4)
	words.add_child(head)
	var who := _txt(str(Database.npcs.get(str(quest.get("npc", "")), {}).get("name", "")), 14, Palette.HONEY_INK)
	who.name = "StoryWho"
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(who)
	var help := MissionUi.help_button(TaskHelp.open.bind("quest", id))
	help.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(help)
	var speech := _txt(str(quest.get("dialogue", "")), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	speech.name = "StorySpeech"
	speech.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	words.add_child(speech)
	if GameState.quest_error(id) == "":
		var overlay := Control.new()
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.add_child(overlay)
		var dot := UiKit.ready_dot()
		overlay.add_child(dot)
		dot.position = Vector2(-4, -4)
	return hero


## Prêmio, discreto, embaixo dos passos: uma linha "Prêmio" + chips pequenos (e o que o passo libera, em texto). Sem prêmio:
## "Este passo avança a história". Pronta (ou já paga, ou sem espaço): a linha vira um cartão dourado com o Pegar.
func _story_rewards(host: Control, id: String) -> void:
	var entries := _prize_entries(id)
	var claimed := GameState.progress.claimed_quests.has(id)
	var ready := GameState.quest_error(id) == ""
	var shortage := not GameState.quest_reward_shortage(id).is_empty()
	var with_button := claimed or ready or shortage
	var outer := UiKit.vbox(2)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiKit.hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(row)
	if with_button:
		var card := _card("StoryRewards", Vector4i(12, 8, 10, 8))
		if ready and not claimed:
			_tint(card, READY_TINT)
		host.add_child(card)
		MissionUi.body(card).add_child(outer)
	else:
		outer.name = "StoryRewards"
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 4)
		pad.add_theme_constant_override("margin_right", 4)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(pad)
		pad.add_child(outer)
	var left := UiKit.hbox(6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(left)
	var title := _txt("Pronto!" if ready and not claimed else "Prêmio", 14, Palette.HONEY_INK if ready and not claimed else SOFT)
	title.name = "RewardTitle"
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left.add_child(title)
	var prizes := UiKit.flow(4)
	prizes.name = "RewardChips"
	prizes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prizes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left.add_child(prizes)
	prizes.visible = not entries.is_empty()
	for entry: Dictionary in entries:
		prizes.add_child(_chip(entry.icon, entry.amount, entry.name))
	var unlocks := _quest_unlocks(id)
	if not unlocks.is_empty():
		var names: Array[String] = []
		for key: String in unlocks:
			names.append(str(Places.unlock_view(key).get("name", "")))
		var opens := _txt("Libera: " + ", ".join(names), 13, SOFT, HORIZONTAL_ALIGNMENT_LEFT, true)
		opens.name = "RewardUnlocks"
		outer.add_child(opens)
	elif entries.is_empty():
		var plain := _txt("pegue para seguir a história" if ready and not claimed else "avança a história", 13, SOFT, HORIZONTAL_ALIGNMENT_LEFT, true)
		plain.name = "RewardStory"
		plain.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		plain.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		left.add_child(plain)
	if with_button:
		var buttons := UiKit.vbox(4)
		buttons.size_flags_horizontal = Control.SIZE_SHRINK_END
		buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(buttons)
		_story_claim(buttons, id, func() -> Vector2: return row.get_global_rect().get_center())


## O que este passo abre ao ser pego: recursos, mundos e lugares cujo requisito de história é ele (até 2).
func _quest_unlocks(id: String) -> Array[String]:
	var keys: Array[String] = []
	var needs := func(requirements: Dictionary) -> bool:
		return id in requirements.get("quests", []) or id in requirements.get("story_gate", [])
	for feature: String in Database.progression.get("features", {}):
		if needs.call(Database.progression.features[feature].get("requirements", {})):
			keys.append("feature:" + feature)
	for world: String in Database.worlds:
		var data: Dictionary = Database.worlds[world]
		if needs.call(data.get("requirements", {})):
			keys.append("world:" + world)
		for place: String in data.get("places", {}):
			var spot: Dictionary = data.places[place]
			if not bool(spot.get("hidden", false)) and needs.call(spot.get("requirements", {})):
				keys.append("place:%s/%s" % [world, place])
	var result: Array[String] = []
	for key: String in keys:
		if str(Places.unlock_view(key).get("name", "")) != "" and key not in result:
			result.append(key)
		if result.size() >= 2:
			break
	return result


## Botão Pegar (e "Liberar espaço" se o depósito estiver cheio) dentro de `into`.
func _story_claim(into: Container, id: String, origin: Callable) -> void:
	var claimed := GameState.progress.claimed_quests.has(id)
	var ready := GameState.quest_error(id) == ""
	var claim := MissionUi.button("go", "Resgatado" if claimed else "Pegar", func() -> void: ProgressionUi.claim_quest_fx(id, origin.call()), 92.0, 16 if not claimed else 13)
	claim.name = "ClaimQuest_" + id
	claim.disabled = claimed or not ready
	if claim.disabled:
		claim.get_node("Frame").modulate = Color(0.48, 0.48, 0.48, 0.65)
		claim.add_theme_color_override("font_disabled_color", Palette.WOOD_CREAM.darkened(0.28))
	into.add_child(claim)
	var shortage := GameState.quest_reward_shortage(id)
	if not claimed and not shortage.is_empty():
		var depot := str(shortage.depot)
		var space := MissionUi.button("go", "Liberar espaço", func() -> void: Places.go({"storage": depot}), 92.0, 12)
		space.name = "QuestSpace_" + id
		into.add_child(space)


# --- Pessoas -------------------------------------------------------------------------------------

func _characters(box: VBoxContainer, groups: Dictionary) -> void:
	var ids: Array[String] = []
	for quests: Array in groups.values(): ids.append_array(quests)
	# Prontas primeiro; depois a história principal antes das missões extras.
	ids.sort_custom(func(a: String, b: String) -> bool:
		var ready_a := GameState.quest_error(a) == ""
		var ready_b := GameState.quest_error(b) == ""
		if ready_a != ready_b: return ready_a
		return ProgressionUi.story_chapter(a) > 0 and ProgressionUi.story_chapter(b) <= 0)
	if ids.is_empty():
		box.add_child(_txt("Ninguém pediu ajuda agora.", 15, SOFT, HORIZONTAL_ALIGNMENT_CENTER, true))
		return
	for id: String in ids:
		box.add_child(_person_card(id))


## Cartão da pessoa: retrato, nome de quem pede, selo História/Extra e o nome da missão; embaixo o passo da vez com a barra e o
## prêmio. Tocar abre o detalhe (os passos com Ir e o Pegar). Pronta e fechada, o Pegar fica à direita, sem abrir.
func _person_card(id: String) -> Control:
	var quest: Dictionary = Database.quests[id]
	var line := str(quest.line)
	var ready := GameState.quest_error(id) == ""
	var open := _line == line
	var card := _card("LineCard_" + line, Vector4i(10, 10, 10, 10))
	card.set_meta("quest", id)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.on_tap(card, choose_line.bind(line))
	if ready and not open:
		_tint(card, READY_TINT)
	var column := UiKit.vbox(8)
	MissionUi.body(card).add_child(column)
	var top := UiKit.hbox(10)
	column.add_child(top)
	var face := MissionUi.portrait(ProgressionUi.npc_portrait(str(quest.npc)), 56.0)
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(face)
	var seen_key := "ui:quest_new:" + id
	if not GameState.progress.seen.has(seen_key):
		var badge := UiKit.short_label("Nova", &"SmallLabel", Palette.HONEY_INK)
		badge.name = "QuestNew"
		badge.add_theme_stylebox_override("normal", UiKit.surface(Palette.HONEY_SOFT, 8))
		face.add_child(badge)
		badge.position = Vector2(0, 38)
		if seen_key not in _seen_quests: _seen_quests.append(seen_key)
	var info := UiKit.vbox(3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(info)
	var head := UiKit.hbox(6)
	info.add_child(head)
	var who := _txt(str(Database.npcs.get(str(quest.npc), {}).get("name", "")), 14, Palette.HONEY_INK)
	who.name = "PersonWho"
	head.add_child(who)
	if line == "secret":
		head.add_child(UiKit.secret_tag())  # selo "Segredo" da missão secreta da vovó (F04b)
	head.add_child(ProgressionUi.quest_kind_tag(id, true))
	var title := _txt(str(quest.name), 16, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.name = "QuestName"
	title.max_lines_visible = 2
	info.add_child(title)
	var action: Control
	if ready and not open:
		action = _go("Pegar", "ClaimQuest_" + id, func() -> void: _claim_characters([id]))
	else:
		action = UiKit.row_chevron(choose_line.bind(line))
		action.name = "OpenLine_" + line
		action.mouse_filter = Control.MOUSE_FILTER_STOP
		if open:
			var disc := action.find_child("RowChevron", true, false) as Control
			disc.pivot_offset = Vector2(10, 10)
			disc.rotation = PI / 2
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(action)
	if not open:
		column.add_child(_person_progress(id, ready))
		return card
	var detail := UiKit.vbox(8)
	detail.name = "LineDetail_" + line
	column.add_child(detail)
	_quest_detail(detail, id)
	if _animate_detail == line:
		Motion.pop_in(detail)
		_animate_detail = ""
	return card


## Faixa do passo da vez no cartão fechado: ícone, barra, n/m e o prêmio.
func _person_progress(id: String, ready: bool) -> Control:
	var goal := ProgressionUi.current_goal(id)
	var target := int(goal.get("target", 1))
	var value := mini(GameState.goal_value(goal), target)
	var row := UiKit.hbox(8)
	row.name = "PersonProgress"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := UiKit.icon(ProgressionUi.goal_icon(goal), 24)
	picture.texture_filter = UiKit.filter_for(picture.texture)
	row.add_child(picture)
	var bar := MissionUi.bar(float(value) / maxf(1.0, target), "", 12.0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	row.add_child(_txt("%d/%d" % [value, target], 14, Palette.GO_INK if ready else SOFT, HORIZONTAL_ALIGNMENT_RIGHT))
	var coins := int(Database.quests[id].rewards.get("coins", 0))
	if coins > 0:
		row.add_child(_chip(StepCardUi.tex("coin"), "+%d" % coins, "PersonPrize"))
	return row


## Detalhe aberto: um cartão por passo (mesmo da História) e, no fim, os prêmios e o Pegar (só quando pronta).
func _quest_detail(box: VBoxContainer, id: String) -> void:
	_goal_cards(box, id, "PersonGoal_")
	var bottom := UiKit.hbox(8)
	bottom.name = "PersonRewards"
	var prizes := UiKit.flow(6)
	prizes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prizes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(prizes)
	for entry: Dictionary in _prize_entries(id):
		prizes.add_child(_chip(entry.icon, entry.amount, entry.name))
	if GameState.quest_error(id) == "":
		bottom.add_child(_go("Pegar", "DetailClaim_" + id, func() -> void: _claim_characters([id])))
	box.add_child(bottom)


# --- Diárias -------------------------------------------------------------------------------------

## Diárias da primeira semana: o "Hoje", o desafio da vovó, o próximo passo das linhas e, discreto, o bilhete do Tiro.
func _week_dailies(box: VBoxContainer) -> void:
	WeekStoryUi.today(box)
	var challenge := GameState.week_challenge()
	if not challenge.is_empty():
		var card := _card("WeekChallenge")
		box.add_child(card)
		var column := UiKit.vbox(8)
		MissionUi.body(card).add_child(column)
		var head := UiKit.hbox(8)
		column.add_child(head)
		head.add_child(MissionUi.portrait(ProgressionUi.npc_portrait("bloblo"), 48.0))
		var words := UiKit.vbox(2)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(words)
		words.add_child(_txt("Desafio da vovó", 14, Palette.HONEY_INK))
		words.add_child(_txt(str(challenge.label), 16, INK, HORIZONTAL_ALIGNMENT_LEFT, true))
		var target := maxi(1, int(challenge.target))
		var value := mini(int(challenge.count), target)
		var paid := bool(challenge.paid)
		var bar := MissionUi.bar(1.0 if paid else float(value) / target, "Prêmio recebido" if paid else "%d/%d" % [value, target], 18.0)
		bar.name = "WeekChallengeBar"
		column.add_child(bar)
		var prize := ProgressionUi.reward_chips(challenge.get("rewards", {}))
		prize.name = "WeekChallengePrize"
		column.add_child(prize)
	WeekStoryUi.next_step(box)
	var surprise := GameState.week_story_surprise()
	if surprise != "":
		var note := _txt("Hoje o Tiro: " + surprise, 14, SOFT, HORIZONTAL_ALIGNMENT_CENTER, true)
		note.name = "WeekSurprise"
		box.add_child(note)


func _routines(box: VBoxContainer, kind: String) -> void:
	if not GameState.routines_unlocked(kind): return
	var section := UiKit.vbox(8)
	section.name = "Routines_" + kind
	box.add_child(section)
	var header := UiKit.hbox(6)
	header.name = "RoutineHeader_" + kind
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	section.add_child(header)
	var title := _txt("Hoje" if kind == "daily" else "Esta semana", 18)
	title.name = "SectionTitle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var clock := PanelContainer.new()
	clock.name = "SectionTimePill"
	clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiKit.surface(Palette.WOOD_INSET, 12)
	style.content_margin_left = 8
	style.content_margin_right = 10
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	clock.add_theme_stylebox_override("panel", style)
	var clock_row := UiKit.hbox(4)
	clock.add_child(clock_row)
	var mark := UiKit.ctl("clock", 16, INK)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	clock_row.add_child(mark)
	var time := _txt(TimeText.short(GameState.routine_seconds_left(kind)), 14)
	time.name = "SectionTime"
	clock_row.add_child(time)
	header.add_child(clock)
	var shown := 0
	for id: String in GameState.routine_ids(kind):
		if GameState.routine_claimed(kind, id): continue
		shown += 1
		section.add_child(_routine_card(kind, id))
	if shown == 0:
		var empty := _card("RoutinesDone_" + kind)
		var row := UiKit.hbox(8)
		row.add_child(UiKit.ctl("check", 24, Palette.GO))
		row.add_child(_txt("Tudo feito por hoje!" if kind == "daily" else "Tudo feito nesta semana!", 15))
		MissionUi.body(empty).add_child(row)
		section.add_child(empty)


## Cartão da diária: anel com o ícone e o progresso, nome, "n/m" e o prêmio; pronta, o Pegar laranja e papel dourado.
## Tocar abre a instrução inteira com o Ir.
func _routine_card(kind: String, id: String) -> Control:
	var data := GameState.routine_data(kind, id)
	var target := GameState.routine_target(kind, id)
	var value := mini(GameState.routine_value(kind, id), target)
	var ready := GameState.routine_error(kind, id) == ""
	var key := kind + "_" + id
	var card := _card("Routine_" + key, Vector4i(10, 8, 10, 8))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.on_tap(card, choose_routine_detail.bind(kind, id))
	if ready:
		_tint(card, READY_TINT)
	var column := UiKit.vbox(8)
	MissionUi.body(card).add_child(column)
	var row := UiKit.hbox(10)
	column.add_child(row)
	row.add_child(UiKit.ring(ProgressionUi.stat_icon(str(data.goal.key)), float(value) / maxi(1, target), Palette.GO if ready else Palette.SKY, 48))
	var info := UiKit.vbox(4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(info)
	var name_label := _txt(str(data.name), 15, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	name_label.max_lines_visible = 2
	info.add_child(name_label)
	var meta := UiKit.hbox(8)
	info.add_child(meta)
	meta.add_child(_txt("%d/%d" % [value, target], 14, Palette.GO_INK if ready else SOFT))
	var coins := int(data.rewards.get("coins", 0))
	if coins > 0:
		meta.add_child(_chip(StepCardUi.tex("coin"), "+%d" % coins, "RoutinePrize"))
	if ready:
		row.add_child(_go("Pegar", "ClaimRoutine_" + key, func() -> void: ProgressionUi.claim_routine_rows(_content, [{"kind": kind, "id": id}])))
	if _routine == key:
		var detail := UiKit.vbox(8)
		detail.name = "RoutineDetail_" + key
		column.add_child(detail)
		detail.add_child(_txt(str(data.get("description", data.name)), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, true))
		var bottom := UiKit.hbox(8)
		detail.add_child(bottom)
		var chips := ProgressionUi.reward_chips(data.rewards)
		chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bottom.add_child(chips)
		if not ready:
			bottom.add_child(_go("Ir", "RoutineGo_" + key, func() -> void: Places.go(Places.goal_target({"type": "stat", "key": data.goal.key}))))
		Motion.pop_in(detail)
	return card


## A casca avisa quando a linha 2 do HUD esvazia ou enche; esta tela ignora: o topo é sempre logo abaixo do HUD completo.
func set_content_top(_top: float) -> void:
	pass
