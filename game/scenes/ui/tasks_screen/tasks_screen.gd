extends PanelContainer
## História, Pessoas e Diárias, com uma sanfona por vez.
var _group := "story"
var _line := ""
var _routine := ""
var _content: Control
var _ready_routines: Array[Dictionary] = []
var _ready_characters: Array[String] = []
var _seen_quests: Array[String] = []
var _claim_all: Button
var _animate_detail := ""
## Moldura de madeira atrás da lista (nos três grupos) e a bandeja de abas por cima da borda de cima.
## A geometria é só função do tamanho da tela e do topo da barra de abas: nada é medido depois do layout.
var _frame_holder: Control
var _frame: NinePatchRect
var _tabs_holder: Control
var _tabs: Control
var _tabs_sig := ""
## A bandeja começa logo abaixo da linha 1 do HUD: a linha 2 fica vazia nesta tela (o "Pegar tudo" mora na lista).
var _content_top := Hud.ROW2_TOP

const FRAME_SIDE := 8.0   # margem da moldura até a borda da tela, igual dos dois lados
const BORDER := 30.0      # madeira da moldura
const PAD := 12.0         # folga entre a madeira e a lista
const STORY_EDGE := 50.0  # FRAME_SIDE + BORDER + PAD: da borda da tela até o conteúdo
const TABS_WIDTH := 0.86  # largura da bandeja em relação à moldura

func _ready() -> void:
	_build_frame()
	_content = SheetBuilder.LiveBox.new(_build)
	%Holder.add_child(_content)
	visibility_changed.connect(_visibility_changed)
	_layout.call_deferred()


func _build_frame() -> void:
	# Fundo da tela inteira igual ao da Mochila (madeira com o papel creme até o topo); o quadro fica na frente.
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var backdrop := Control.new()
	backdrop.name = "MissionBackdrop"
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	move_child(backdrop, 0)
	BagUi.frame(backdrop, "frame", Vector4(14, 150, 14, 77), "Frame")
	_frame_holder = Control.new()
	_frame_holder.name = "MissionFrame"
	_frame_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame_holder)
	move_child(_frame_holder, 1)
	_frame = MissionUi.frame(_frame_holder, "frame", Vector4(BORDER, BORDER, BORDER, BORDER), "Frame", Vector4.ZERO, false)
	_tabs_holder = Control.new()
	_tabs_holder.name = "MissionTabs"
	_tabs_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tabs_holder)
	(%Scroll as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	resized.connect(_layout)


## Barra de abas da casca (arte ou painel, o que estiver mais alto), em coordenadas locais deste painel.
func _bar_top_local() -> float:
	var host := get_tree().root.find_child("Main", true, false)
	var top := INF
	if host:
		for node_name: String in ["TabBarArt", "TabBar"]:
			var bar := host.find_child(node_name, true, false) as Control
			if bar and bar.is_visible_in_tree():
				top = minf(top, bar.get_global_rect().position.y)
				if not bar.resized.is_connected(_layout):
					bar.resized.connect(_layout)
	return (top - global_position.y) if top != INF else size.y - 96.0


## Largura da tela: nunca a do conteúdo (um texto largo não pode alargar a moldura nem a bandeja).
func _screen_width() -> float:
	return minf(size.x, get_viewport_rect().size.x)


func _frame_top() -> float:
	return _content_top + MissionUi.TRAY_HEIGHT / 2.0


## Posiciona moldura, bandeja e lista a partir de: tamanho da tela, `_content_top` e topo da barra de abas.
## Roda só em resized/visibilidade/mudança da barra (nunca na reconstrução de 1 s do conteúdo).
func _layout() -> void:
	if not is_inside_tree() or size.x <= 0.0:
		return
	var panel := get_theme_stylebox("panel")
	var inset := panel.get_margin(SIDE_LEFT)
	var side := roundi(STORY_EDGE - inset)
	var top := _frame_top()
	var bottom := _bar_top_local() - 2.0
	var scroll_top := top + BORDER + PAD
	var scroll_end := bottom - BORDER - PAD
	var margins := {
		"margin_left": side,
		"margin_right": side,
		"margin_top": roundi(scroll_top - panel.get_margin(SIDE_TOP)),
		"margin_bottom": roundi(size.y - panel.get_margin(SIDE_BOTTOM) - scroll_end),
	}
	for key: String in margins:
		if $Margin.get_theme_constant(key) != int(margins[key]):
			$Margin.add_theme_constant_override(key, int(margins[key]))
	# Os dois suportes são filhos diretos do PanelContainer: a origem deles é a margem do estilo.
	var origin := Vector2(inset, panel.get_margin(SIDE_TOP))
	var frame_width := _screen_width() - 2.0 * FRAME_SIDE
	_frame.position = Vector2(FRAME_SIDE, top) - origin
	_frame.size = Vector2(frame_width, bottom - top) * 3.0
	_place_tabs()


func _place_tabs() -> void:
	if _tabs == null or not is_instance_valid(_tabs):
		return
	var panel := get_theme_stylebox("panel")
	# Cada aba tem sempre a largura de um terço da bandeja cheia: com menos grupos a bandeja encolhe (não estica a aba).
	var full := roundf((_screen_width() - 2.0 * FRAME_SIDE) * TABS_WIDTH)
	var count := maxi(1, _tabs.get_node("TabRow").get_child_count())
	var tab_width := (full - 12.0 - 8.0) / 3.0
	var tabs_width := roundf(12.0 + count * tab_width + (count - 1) * 4.0)
	_tabs.position = Vector2(roundf(_screen_width() / 2.0 - tabs_width / 2.0) - panel.get_margin(SIDE_LEFT), _content_top - panel.get_margin(SIDE_TOP))
	_tabs.size = Vector2(tabs_width, MissionUi.TRAY_HEIGHT)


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
	box.add_theme_constant_override("separation", 12)
	if GameState.progress.chapter_index() <= GameState.week_last_chapter():
		# Semana: História (o passo principal) e Pessoas (as missões paralelas, ex.: da vovó). Diárias ficam no "Hoje".
		_ready_routines.clear()
		_ready_characters.clear()
		var week_people := _character_quests()
		for ids: Array in week_people.values():
			for id: String in ids:
				if GameState.quest_error(id) == "": _ready_characters.append(id)
		_update_groups(week_people)
		if _group == "characters":
			_add_claim_all(box)
			_characters(box, week_people)
		elif _group == "timed":
			_week_dailies(box)
		else:
			_story_card(box)
		sync_hud()
		return
	_ready_routines.clear()
	_ready_characters.clear()
	for kind: String in ["daily", "weekly"]:
		for id: String in GameState.routine_ids(kind):
			if GameState.routine_error(kind, id) == "": _ready_routines.append({"kind": kind, "id": id})
	var characters := _character_quests()
	for ids: Array in characters.values():
		for id: String in ids:
			if GameState.quest_error(id) == "": _ready_characters.append(id)
	_update_groups(characters)
	_add_claim_all(box)
	match _group:
		"story": _story_card(box)
		"characters": _characters(box, characters)
		"timed":
			_routines(box, "daily")
			_routines(box, "weekly")
	sync_hud()

func _update_groups(characters: Dictionary) -> void:
	if _group == "characters" and characters.is_empty(): _group = "story"
	var in_week := GameState.progress.chapter_index() <= GameState.week_last_chapter()
	if _group == "timed" and not in_week and not GameState.routines_unlocked("daily"): _group = "story"
	var current := GameState.progress.current_main_quest()
	var entries: Array[Dictionary] = [{"id": "story", "text": "História", "alert": current != "" and GameState.quest_error(current) == ""}]
	# As três abas aparecem sempre (o topo é igual em todos os grupos); as fechadas ganham cadeado e explicam no toque.
	entries.append({"id": "characters", "text": "Pessoas", "alert": not _ready_characters.is_empty(),
		"locked": "" if not characters.is_empty() else "Pessoas libera quando alguém da vila te pedir ajuda"})
	entries.append({"id": "timed", "text": "Diárias", "alert": not _ready_routines.is_empty(),
		"locked": "" if in_week or GameState.routines_unlocked("daily") else "Diárias liberam mais adiante na história"})
	# As abas só são recriadas quando algo visível muda; a bandeja não mexe de lugar nem a cada segundo.
	var sig := _group
	for entry: Dictionary in entries: sig += "|%s:%s:%s" % [entry.id, entry.alert, entry.get("locked", "")]
	if sig == _tabs_sig and _tabs != null and is_instance_valid(_tabs): return
	_tabs_sig = sig
	if _tabs != null and is_instance_valid(_tabs):
		_tabs_holder.remove_child(_tabs)
		_tabs.queue_free()
	_tabs = MissionUi.tabs(entries, _group, choose_group)
	_tabs_holder.add_child(_tabs)
	_place_tabs()

## A casca chama depois de trocar a tela, liberando o espaço dos anéis do Tiro.
func sync_hud() -> void:
	var host := get_tree().root.find_child("Main", true, false)
	if not host: return
	var hud := host.find_child("TopBar", true, false) as Hud
	if is_visible_in_tree(): hud.set_row2_right(null)


## "Pegar tudo" no topo da lista, à direita (fora do HUD: a bandeja não anda quando ele aparece).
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

func _characters(box: VBoxContainer, groups: Dictionary) -> void:
	var ids: Array[String] = []
	for quests: Array in groups.values(): ids.append_array(quests)
	# Prontas primeiro; depois a história principal antes das missões extras.
	ids.sort_custom(func(a: String, b: String) -> bool:
		var ready_a := GameState.quest_error(a) == ""
		var ready_b := GameState.quest_error(b) == ""
		if ready_a != ready_b: return ready_a
		return ProgressionUi.story_chapter(a) > 0 and ProgressionUi.story_chapter(b) <= 0)
	var list := UiKit.list_card(box)
	for id: String in ids:
		var quest: Dictionary = Database.quests[id]
		var line := str(quest.line)
		var ready := GameState.quest_error(id) == ""
		var goal := ProgressionUi.current_goal(id)
		var target := int(goal.get("target", 1))
		var meta := UiKit.hbox(4)
		if line == "secret":
			meta.add_child(UiKit.secret_tag())  # selo "Segredo" da missão secreta da vovó (F04b)
		meta.add_child(ProgressionUi.quest_kind_tag(id, true))
		meta.add_child(UiKit.icon(ProgressionUi.goal_icon(goal), 20))
		meta.add_child(UiKit.short_label("%d/%d" % [mini(GameState.goal_value(goal), target), target], &"SmallLabel", Palette.GO_INK if ready else Palette.INK_SOFT))
		# Aberta, o Pegar fica só dentro do detalhe (laranja); a linha mostra a setinha para recolher.
		var quick := ready and _line != line
		var action: Control
		if quick:
			# Pegar laranja (mesmo padrão do detalhe); STOP impede o toque de abrir o cartão da linha.
			action = MissionUi.button("go", "Pegar", func() -> void: _claim_characters([id]), 88.0)
			action.mouse_filter = Control.MOUSE_FILTER_STOP
		else:
			action = UiKit.row_chevron(choose_line.bind(line))
		action.name = "ClaimQuest_" + id if quick else "OpenLine_" + line
		# Linha sempre branca (o verde fica no Pegar e no n/n); o Pegar fica à direita, como nas Diárias.
		var row := UiKit.list_row(ProgressionUi.npc_portrait(str(quest.npc)), str(quest.name), [meta], action, choose_line.bind(line), false)
		row.name = "LineCard_" + line
		row.set_meta("quest", id)
		var top := row.get_child(0).get_child(0) as HBoxContainer
		_compact_name(top)
		# Nomes de missão de pessoa são longos: quebram em até duas linhas em vez de cortar.
		for node: Node in top.find_children("*", "Label", true, false):
			var title := node as Label
			if title.name == &"QuestKindText": continue  # o selo História/Extra não quebra nem corta
			if title.theme_type_variation == &"":
				title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				title.max_lines_visible = 2
				title.clip_text = false
				title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var face := top.get_child(0) as PanelContainer
		(face.get_child(0) as TextureRect).custom_minimum_size = Vector2(44, 44)
		if not ready and int(quest.rewards.get("coins", 0)) > 0:
			meta.add_child(UiKit.chip(UiKit.ui_icon("coin"), "+%d" % int(quest.rewards.get("coins", 0)), null, "prize"))
		var seen_key := "ui:quest_new:" + id
		if not GameState.progress.seen.has(seen_key):
			var overlay := Control.new()
			overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
			face.add_child(overlay)
			var badge := UiKit.short_label("Nova", &"SmallLabel", Palette.HONEY_INK)
			badge.name = "QuestNew"
			badge.add_theme_stylebox_override("normal", UiKit.surface(Palette.HONEY_SOFT, 8))
			overlay.add_child(badge)
			badge.position = Vector2(0, 28)
			if seen_key not in _seen_quests: _seen_quests.append(seen_key)
		list.add_child(row)
		if _line == line:
			var detail := UiKit.vbox(8)
			detail.name = "LineDetail_" + line
			(row.get_child(0) as VBoxContainer).add_child(detail)
			_quest_detail(detail, id)
			if _animate_detail == line:
				Motion.pop_in(detail)
				_animate_detail = ""
			var disc := action.find_child("RowChevron", true, false) as Control
			if disc:
				disc.pivot_offset = Vector2(10, 10)
				disc.rotation = PI / 2

## Diárias da primeira semana: o "Hoje", o desafio da vovó, o próximo passo das linhas e, discreto, o bilhete do Tiro.
func _week_dailies(box: VBoxContainer) -> void:
	WeekStoryUi.today(box)
	var challenge := GameState.week_challenge()
	if not challenge.is_empty():
		var card := StepCardUi.inner_card(box, "WeekChallenge")
		card.add_child(_week_label("Desafio da vovó", 20))
		card.add_child(_week_label(str(challenge.label)))
		var target := maxi(1, int(challenge.target))
		var value := mini(int(challenge.count), target)
		var paid := bool(challenge.paid)
		var bar := MissionUi.bar(1.0 if paid else float(value) / target, "Prêmio recebido" if paid else "%d/%d" % [value, target])
		bar.name = "WeekChallengeBar"
		card.add_child(bar)
		var prize := ProgressionUi.reward_chips(challenge.get("rewards", {}))
		prize.name = "WeekChallengePrize"
		card.add_child(prize)
	WeekStoryUi.next_step(box)
	var surprise := GameState.week_story_surprise()
	if surprise != "":
		var note := _week_label("Hoje o Tiro: " + surprise, 14)
		note.name = "WeekSurprise"
		note.modulate = Color(1, 1, 1, 0.7)
		box.add_child(note)


func _week_label(value: String, px: int = 16) -> Label:
	var note := StepCardUi.wood(value, px)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return note


func _story_card(box: VBoxContainer) -> void:
	var index := GameState.progress.chapter_index()
	var current := GameState.progress.current_main_quest()
	var displayed := GameState.progress.displayed_main_quest()
	var card := UiKit.vbox(8)
	card.name = "StoryCard"
	box.add_child(card)
	var finished: bool = index > Database.progression.chapters.size()
	if finished:
		card.add_child(MissionUi.chapter_pill("História", roundf((_screen_width() - 2.0 * STORY_EDGE) * 0.86)))
		_story_done(card)
		return
	card.add_child(_chapter_strip(index, current))
	if displayed != "":
		var shared := str(Database.quests[current].get("shared_with", "")) != ""
		card.add_child(_story_hero(displayed))
		if shared:
			var guidance := MissionUi.text("A história segue com " + str(Database.npcs.get(str(Database.quests[displayed].npc), {}).get("name", "")), 14, Palette.WOOD_CREAM, 3)
			guidance.name = "SharedQuestGuidance"
			guidance.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			card.add_child(guidance)
		_story_steps(card, displayed)
	var full := MissionUi.link("História completa ›", func() -> void: MissionUi.story_book())
	full.name = "StoryFull"
	card.add_child(full)


## Cartão do capítulo: "Capítulo N" pequeno + nome grande à esquerda; à direita as bolinhas dos passos e "Y/Z".
## Ordem real das bolinhas: feitos (verde) primeiro, depois o da vez (dourado) e os próximos (apagados). Um passo
## pode ser concluído fora de ordem (missão de pessoa ligada por `shared_with`); por isso não se usa a posição na lista.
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
	var header := MissionUi.card("card", Vector4i(14, 8, 14, 8), "ChapterStrip")
	var row := UiKit.hbox(8)
	MissionUi.body(header).add_child(row)
	var names := UiKit.vbox(0)
	names.name = "ChapterPlaque"
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(names)
	var number := MissionUi.text("Capítulo %d" % index, 14, Palette.WOOD_INK, 0, HORIZONTAL_ALIGNMENT_LEFT)
	number.name = "ChapterNumber"
	names.add_child(number)
	var title := MissionUi.text(str(GameState.current_chapter().get("name", "")), 20, Palette.WOOD_INK, 0, HORIZONTAL_ALIGNMENT_LEFT)
	title.name = "ChapterTitle"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(40, 0)
	names.add_child(title)
	var side := UiKit.vbox(4)
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(side)
	var dots := UiKit.flow(2)
	dots.alignment = FlowContainer.ALIGNMENT_END
	dots.custom_minimum_size = Vector2(minf(ordered.size() * 12.0, 96.0), 0)
	side.add_child(dots)
	for i in ordered.size():
		var id := ordered[i]
		var is_done := i < done
		var is_now := id == current
		var dot := PanelContainer.new()
		dot.name = "ChapterStep_" + id
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.custom_minimum_size = Vector2(10, 10)
		var style := UiKit.surface(Palette.GO if is_done else (Palette.HONEY if is_now else Palette.WOOD_INSET), 5)
		style.border_color = Palette.WOOD_INK
		style.set_border_width_all(2 if is_now else 1)
		dot.add_theme_stylebox_override("panel", style)
		dot.modulate = Color(1, 1, 1, 1.0 if (is_done or is_now) else 0.6)
		dots.add_child(dot)
	var caption := MissionUi.text("%d/%d" % [mini(done + 1, maxi(1, ids.size())), ids.size()], 15, Palette.WOOD_INK, 0, HORIZONTAL_ALIGNMENT_RIGHT)
	caption.name = "ChapterStepCaption"
	side.add_child(caption)
	return header


## História toda concluída: o cartão diz onde estamos; só o Álbum é botão, a história completa é um link.
func _story_done(card: VBoxContainer) -> void:
	var done := MissionUi.card("card", Vector4i(12, 12, 12, 12), "StoryDone")
	var heading := UiKit.hbox(8)
	var title := MissionUi.text("Nosso lugar no mundo", 17, Palette.WOOD_INK, 0, HORIZONTAL_ALIGNMENT_LEFT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	heading.add_child(UiKit.ctl("check", 22, Palette.GO))
	MissionUi.body(done).add_child(heading)
	card.add_child(done)
	var album := MissionUi.button("go", "Álbum", func() -> void: AlbumScreen.open())
	album.name = "StoryAlbum"
	card.add_child(album)
	var full := MissionUi.link("História completa ›", func() -> void: MissionUi.story_book())
	full.name = "StoryFull"
	card.add_child(full)


## Cartão de quem pede: retrato 64 à esquerda; à direita o nome do personagem (pequeno, laranja) com o "?" e a fala
## INTEIRA, quantas linhas precisar. O progresso da missão mora nos passos, não aqui.
func _story_hero(id: String) -> Control:
	var quest: Dictionary = Database.quests[id]
	var hero := MissionUi.card("card", Vector4i(12, 8, 12, 8), "StoryHero")
	var row := UiKit.hbox(10)
	MissionUi.body(hero).add_child(row)
	var picture := MissionUi.portrait(ProgressionUi.npc_portrait(str(quest.get("npc", ""))), 64.0)
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(picture)
	var info := UiKit.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(info)
	var head := UiKit.hbox(4)
	info.add_child(head)
	var who := MissionUi.text(str(Database.npcs.get(str(quest.get("npc", "")), {}).get("name", "")), 14, Palette.HONEY_INK, 0, HORIZONTAL_ALIGNMENT_LEFT)
	who.name = "StoryWho"
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(who)
	var help := MissionUi.help_button(TaskHelp.open.bind("quest", id))
	help.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(help)
	var speech := MissionUi.text(str(quest.get("dialogue", "")), 15, Palette.WOOD_INK, 0, HORIZONTAL_ALIGNMENT_LEFT)
	speech.name = "StorySpeech"
	speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	speech.custom_minimum_size = Vector2(40, 0)
	speech.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(speech)
	if GameState.quest_error(id) == "":
		var overlay := Control.new()
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hero.add_child(overlay)
		var dot := UiKit.ready_dot()
		overlay.add_child(dot)
		dot.position = Vector2(3, 3)
	return hero


## A missão tem algum chip de prêmio para mostrar (mesma conta de `_story_rewards`)?
func _has_prize_chips(id: String) -> bool:
	var gains: Dictionary = Database.quests[id].get("rewards", {})
	if int(gains.get("coins", 0)) > 0 or not gains.get("items", {}).is_empty():
		return true
	for collection: String in gains.get("collections", []):
		if not GameState.progress.collection.has(collection):
			return true
	return false


## Linha de ações do cartão da tarefa: prêmios (chips bege com ícone + "+N") à esquerda e UM botão à direita —
## Pegar (ou Resgatado/Liberar espaço) quando a missão está pronta ou paga; senão Ir, que vai ao primeiro passo pendente.
func _story_rewards(host: Control, id: String) -> void:
	var quest: Dictionary = Database.quests[id]
	var gains: Dictionary = quest.rewards
	var entries: Array[Dictionary] = []
	if int(gains.get("coins", 0)) > 0:
		entries.append({"icon": UiKit.ui_icon("coin"), "amount": "+%d" % int(gains.coins), "name": "Prize_coins"})
	for item: String in gains.get("items", {}):
		entries.append({"icon": Database.item_icon(item), "amount": "+%d" % int(gains.items[item]), "name": "Prize_" + item})
	for collection: String in gains.get("collections", []):
		if not GameState.progress.collection.has(collection):
			entries.append({"icon": UiKit.ui_icon("item_accessory_set"), "amount": "+1", "name": "Prize_" + collection})
	var row := UiKit.hbox(8)
	row.name = "StoryRewards" if not entries.is_empty() else "StoryClaimBare"
	host.add_child(row)
	var prizes := UiKit.flow(6)
	prizes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prizes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(prizes)
	for entry: Dictionary in entries:
		prizes.add_child(_prize_chip(entry.icon, entry.amount, entry.name))
	var column := UiKit.vbox(4)
	column.size_flags_horizontal = Control.SIZE_SHRINK_END
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(column)
	var claimed := GameState.progress.claimed_quests.has(id)
	if claimed or GameState.quest_error(id) == "" or not GameState.quest_reward_shortage(id).is_empty():
		_story_claim(column, id, func() -> Vector2: return row.get_global_rect().get_center())
		return
	var first: Dictionary = {}
	for goal: Dictionary in quest.goals:
		if GameState.goal_value(goal) < int(goal.get("target", 1)):
			first = goal
			break
	var target_place := Places.quest_target(id, first) if not first.is_empty() else {}
	var go := MissionUi.button("go", "Ir" if not target_place.is_empty() else "Como fazer", func() -> void:
		if target_place.is_empty(): TaskHelp.open("quest", id)
		else: Places.go(target_place), MissionUi.BUTTON.x, 16 if not target_place.is_empty() else 12)
	go.name = "QuestGo_" + id
	column.add_child(go)


## Chip de prêmio: pílula bege com o ícone e "+N" legíveis.
func _prize_chip(icon: Texture2D, amount: String, node_name: String) -> Control:
	var chip := PanelContainer.new()
	chip.name = node_name
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiKit.surface(Palette.WOOD_INSET, 12)
	style.content_margin_left = 8
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	chip.add_theme_stylebox_override("panel", style)
	var inner := UiKit.hbox(6)
	chip.add_child(inner)
	var picture := UiKit.icon(icon, 28)
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	inner.add_child(picture)
	var label := MissionUi.text(amount, 16, Palette.WOOD_INK, 0, HORIZONTAL_ALIGNMENT_LEFT)
	label.name = "Amount"
	inner.add_child(label)
	return chip


## Botão Pegar (e "Liberar espaço" se o depósito estiver cheio) dentro de `into`.
func _story_claim(into: Container, id: String, origin: Callable) -> void:
	var claimed := GameState.progress.claimed_quests.has(id)
	var ready := GameState.quest_error(id) == ""
	var claim := MissionUi.button("go", "Resgatado" if claimed else "Pegar", func() -> void: ProgressionUi.claim_quest_fx(id, origin.call()))
	claim.name = "ClaimQuest_" + id
	claim.disabled = claimed or not ready
	if claim.disabled:
		claim.get_node("Frame").modulate = Color(0.48, 0.48, 0.48, 0.65)
		claim.add_theme_color_override("font_disabled_color", Palette.WOOD_CREAM.darkened(0.28))
	into.add_child(claim)
	# Objetivos cumpridos com depósito cheio: mantém o caminho para liberar espaço.
	var shortage := GameState.quest_reward_shortage(id)
	if not claimed and not shortage.is_empty():
		var depot := str(shortage.depot)
		var space := MissionUi.button("go", "Liberar espaço", func() -> void: Places.go({"storage": depot}), MissionUi.BUTTON.x, 12)
		space.name = "QuestSpace_" + id
		into.add_child(space)


## Cartão da tarefa (um por passo, por fazer primeiro): ícone 40 + texto inteiro; embaixo a barra fina com "n/m" (ou ✓).
## Passo pendente que não é o primeiro leva um Ir próprio (`GoalGo_<i>`, cada passo tem o seu destino). Prêmios e o
## botão grande ficam numa linha só: dentro do cartão se a missão tem um passo, num cartão próprio se tem vários.
func _story_steps(card: VBoxContainer, id: String) -> void:
	var quest: Dictionary = Database.quests[id]
	var first_open := -1
	var order: Array[int] = []
	var finished: Array[int] = []
	for i in quest.goals.size():
		var check_goal: Dictionary = quest.goals[i]
		if GameState.goal_value(check_goal) >= int(check_goal.get("target", 1)): finished.append(i)
		else: order.append(i)
	if not order.is_empty(): first_open = order[0]
	order.append_array(finished)
	var last_body: VBoxContainer = null
	var open_body: VBoxContainer = null
	for i: int in order:
		var goal: Dictionary = quest.goals[i]
		var target := int(goal.get("target", 1))
		var value := mini(GameState.goal_value(goal), target)
		var complete := value >= target
		var step := MissionUi.card("card", Vector4i(12, 10, 12, 10), "StoryGoal_%d" % i)
		if complete:
			step.get_node("Art/Frame").self_modulate = Color(0.90, 1.0, 0.90)
		var lines := UiKit.vbox(6)
		MissionUi.body(step).add_child(lines)
		last_body = lines
		if i == first_open:
			open_body = lines
		var top := UiKit.hbox(10)
		lines.add_child(top)
		if str(goal.get("type", "")) == "growth":
			var holder := MissionUi.tile(null, "", "", Vector2(40, 40))
			(holder.get_child(1) as CenterContainer).add_child(ProgressionUi._growth_silhouette(goal, value, 30))
			top.add_child(holder)
		else:
			top.add_child(MissionUi.tile(ProgressionUi.goal_icon(goal), "", "", Vector2(40, 40)))
		var words := MissionUi.text(str(goal.get("label", "")), 16, Palette.WOOD_INK, 0, HORIZONTAL_ALIGNMENT_LEFT)
		words.name = "StepText"
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size = Vector2(40, 0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(words)
		var meter := UiKit.hbox(8)
		lines.add_child(meter)
		var bar := MissionUi.bar(float(value) / maxf(1.0, target), "", 14.0)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		meter.add_child(bar)
		if complete:
			var done_box := Control.new()
			done_box.name = "StepDone_%d" % i
			done_box.custom_minimum_size = Vector2(36, 24)
			done_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var mark := UiKit.ctl("check", 20, Palette.GO)
			done_box.add_child(mark)
			mark.position = Vector2(16, 2)
			meter.add_child(done_box)
		else:
			var count := MissionUi.text("%d/%d" % [value, target], 15, Palette.WOOD_INK, 0, HORIZONTAL_ALIGNMENT_RIGHT)
			count.name = "StepPill_%d" % i
			count.custom_minimum_size = Vector2(36, 24)
			meter.add_child(count)
			if i != first_open:
				# Este passo tem destino próprio; o Ir grande da linha de ações leva ao primeiro pendente.
				var target_place := Places.quest_target(id, goal)
				var go := MissionUi.button("go", "Ir" if not target_place.is_empty() else "Como fazer", func() -> void:
					if target_place.is_empty(): TaskHelp.open("quest", id)
					else: Places.go(target_place), MissionUi.BUTTON.x, 16 if not target_place.is_empty() else 12)
				go.name = "GoalGo_%d" % i
				go.size_flags_horizontal = Control.SIZE_SHRINK_END
				lines.add_child(go)
		card.add_child(step)
	if order.size() == 1 and last_body != null:
		_story_rewards(last_body, id)
	elif not _has_prize_chips(id) and last_body != null:
		# Sem prêmio para mostrar, um cartão só com o botão parecia vazio: o Ir (ou Pegar) vai no cartão do
		# primeiro passo pendente (ou no último, com tudo feito).
		_story_rewards(open_body if open_body != null else last_body, id)
	else:
		var actions := MissionUi.card("card", Vector4i(12, 10, 12, 10), "StoryActions")
		card.add_child(actions)
		_story_rewards(MissionUi.body(actions), id)


## Detalhe aberto dentro da linha da pessoa, no mesmo padrão da Principal: um cartão de papel por passo (por fazer
## primeiro; ícone 40 + texto inteiro, barra fina com "n/m" ou ✓, papel esverdeado se feito e o Ir compacto embaixo à
## direita) e, no fim, uma linha com os prêmios (chips) e o Pegar (apagado enquanto falta algo).
func _quest_detail(box: VBoxContainer, id: String) -> void:
	var quest: Dictionary = Database.quests[id]
	var order: Array[int] = []
	var finished: Array[int] = []
	for i in quest.goals.size():
		var check_goal: Dictionary = quest.goals[i]
		if GameState.goal_value(check_goal) >= int(check_goal.get("target", 1)): finished.append(i)
		else: order.append(i)
	order.append_array(finished)
	var first_open := true
	for i: int in order:
		var goal: Dictionary = quest.goals[i]
		var target := int(goal.get("target", 1))
		var value := mini(GameState.goal_value(goal), target)
		var complete := value >= target
		var step := MissionUi.card("card", Vector4i(12, 10, 12, 10), "PersonGoal_%d" % i)
		if complete:
			step.get_node("Art/Frame").self_modulate = Color(0.90, 1.0, 0.90)
		var lines := UiKit.vbox(6)
		MissionUi.body(step).add_child(lines)
		var top := UiKit.hbox(10)
		lines.add_child(top)
		top.add_child(MissionUi.tile(ProgressionUi.goal_icon(goal), "", "", Vector2(40, 40)))
		var words := MissionUi.text(str(goal.get("label", "")), 16, Palette.WOOD_INK, 0, HORIZONTAL_ALIGNMENT_LEFT)
		words.name = "StepText"
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size = Vector2(40, 0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(words)
		var meter := UiKit.hbox(8)
		lines.add_child(meter)
		var bar := MissionUi.bar(float(value) / maxf(1.0, target), "", 14.0)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		meter.add_child(bar)
		if complete:
			var done_box := Control.new()
			done_box.name = "StepDone_%d" % i
			done_box.custom_minimum_size = Vector2(36, 24)
			done_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var mark := UiKit.ctl("check", 20, Palette.GO)
			done_box.add_child(mark)
			mark.position = Vector2(16, 2)
			meter.add_child(done_box)
		else:
			var count := MissionUi.text("%d/%d" % [value, target], 15, Palette.WOOD_INK, 0, HORIZONTAL_ALIGNMENT_RIGHT)
			count.name = "StepPill_%d" % i
			count.custom_minimum_size = Vector2(36, 24)
			meter.add_child(count)
			var place := Places.goal_target(goal)
			var go := MissionUi.button("go", "Ir" if not place.is_empty() else "Como fazer", func() -> void:
				if place.is_empty(): TaskHelp.open("quest", id)
				else: Places.go(place), MissionUi.BUTTON.x, 16 if not place.is_empty() else 12)
			go.name = ("QuestGo_" + id) if first_open else "GoalGo_%d" % i
			go.size_flags_horizontal = Control.SIZE_SHRINK_END
			go.mouse_filter = Control.MOUSE_FILTER_STOP  # o toque não sobe para a linha (senão ela fecha antes do Ir)
			first_open = false
			lines.add_child(go)
		box.add_child(step)
	# Prêmios (chips) e o Pegar, numa linha só, como na Principal.
	var bottom := UiKit.hbox(8)
	bottom.name = "PersonRewards"
	var prizes := UiKit.flow(6)
	prizes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prizes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(prizes)
	var gains: Dictionary = quest.rewards
	if int(gains.get("coins", 0)) > 0:
		prizes.add_child(_prize_chip(UiKit.ui_icon("coin"), "+%d" % int(gains.coins), "Prize_coins"))
	for item: String in gains.get("items", {}):
		prizes.add_child(_prize_chip(Database.item_icon(item), "+%d" % int(gains.items[item]), "Prize_" + item))
	var ready := GameState.quest_error(id) == ""
	var claim := MissionUi.button("go", "Pegar", func() -> void: _claim_characters([id]), MissionUi.BUTTON.x)
	claim.name = "DetailClaim_" + id
	claim.mouse_filter = Control.MOUSE_FILTER_STOP
	claim.disabled = not ready
	if claim.disabled:
		claim.get_node("Frame").modulate = Color(0.48, 0.48, 0.48, 0.65)
		claim.add_theme_color_override("font_disabled_color", Palette.WOOD_CREAM.darkened(0.28))
	bottom.add_child(claim)
	box.add_child(bottom)


func _routines(box: VBoxContainer, kind: String) -> void:
	if not GameState.routines_unlocked(kind): return
	var section := UiKit.vbox(8)
	section.name = "Routines_" + kind
	box.add_child(section)
	section.add_child(MissionUi.section_pill("Hoje" if kind == "daily" else "Esta semana", TimeText.short(GameState.routine_seconds_left(kind)), "RoutineHeader_" + kind))
	var list := UiKit.list_card(section)
	var shown := 0
	for id: String in GameState.routine_ids(kind):
		if GameState.routine_claimed(kind, id): continue
		shown += 1
		var data := GameState.routine_data(kind, id)
		var target := GameState.routine_target(kind, id)
		var value := mini(GameState.routine_value(kind, id), target)
		var ready := GameState.routine_error(kind, id) == ""
		var key := kind + "_" + id
		var action := MissionUi.button("go", "Pegar", func() -> void: ProgressionUi.claim_routine_rows(_content, [{"kind": kind, "id": id}]), 88.0)
		action.name = "ClaimRoutine_" + key
		# A linha abre a sanfona no down. Não deixe esse gesto reconstruir o botão antes do up.
		action.mouse_filter = Control.MOUSE_FILTER_STOP
		action.disabled = not ready
		if action.disabled:
			action.get_node("Frame").modulate = Color(0.48, 0.48, 0.48, 0.65)
			action.add_theme_color_override("font_disabled_color", Palette.WOOD_CREAM.darkened(0.28))
		var row := UiKit.list_row(null, str(data.name), [UiKit.short_label("%d/%d" % [value, target], &"SmallLabel", Palette.GO_INK if ready else Palette.INK_SOFT)], action, choose_routine_detail.bind(kind, id), false)
		row.name = "Routine_" + key
		var top := row.get_child(0).get_child(0) as HBoxContainer
		_compact_name(top)
		top.get_child(0).free()
		var ring := UiKit.ring(ProgressionUi.stat_icon(str(data.goal.key)), float(value) / maxi(1, target), Palette.GO if ready else Palette.SKY, 44)
		top.add_child(ring)
		top.move_child(ring, 0)
		if not ready and int(data.rewards.get("coins", 0)) > 0:
			var meta := top.get_child(1).get_child(1) as FlowContainer
			meta.add_child(UiKit.chip(UiKit.ui_icon("coin"), "+%d" % int(data.rewards.get("coins", 0)), null, "prize"))
		list.add_child(row)
		if _routine == key:
			var detail := UiKit.vbox(8)
			detail.name = "RoutineDetail_" + key
			(row.get_child(0) as VBoxContainer).add_child(detail)
			detail.add_child(UiKit.label(str(data.get("description", data.name))))
			detail.add_child(ProgressionUi.reward_chips(data.rewards))
			detail.add_child(UiKit.soft("Ir →", func() -> void: Places.go(Places.goal_target({"type": "stat", "key": data.goal.key})), null, true))
			Motion.pop_in(detail)
	if shown == 0: list.add_child(UiKit.list_row(UiKit.ctl_icon("check"), "Tudo feito por hoje!" if kind == "daily" else "Tudo feito nesta semana!", []))


## A linha inteira abre o detalhe; nome curto não disputa espaço com o disco de uma seta.
func _compact_name(top: HBoxContainer) -> void:
	top.add_theme_constant_override("separation", 4)
	for node: Node in top.find_children("*", "Label", true, false):
		var title := node as Label
		if title.name == &"QuestKindText": continue
		if title.theme_type_variation == &"":
			title.autowrap_mode = TextServer.AUTOWRAP_OFF
			title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			title.clip_text = true
			MissionUi.tap_full_text(title)


## A casca avisa quando a linha 2 do HUD esvazia ou enche; esta tela ignora: o topo é sempre logo abaixo do HUD
## completo, para a moldura e a bandeja não andarem ao trocar de aba ou ao aparecer o "Pegar tudo".
func set_content_top(_top: float) -> void:
	pass
