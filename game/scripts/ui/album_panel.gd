class_name AlbumPanel
extends Control
## Álbum de cartas no molde da cozinha v2 / Livro de receitas / Caderninho (refeito em 03/12/2026): a mesma moldura de madeira entre
## a linha 1 do HUD e a tábua de abas, a mesma coluna de conteúdo (`g.ix0`..`g.ix1`) e as peças `cv_*` (`CookV2`). Não é uma folha
## (`Sheet`): é um Control filho da casca (`Main`), z 4 absoluto, com a linha 2 do HUD e a pílula do mundo escondidas enquanto
## aberto. Toque fora, X, Esc, abrir outra folha (menos a ajuda de um material da carta), trocar de aba ou viajar fecham.
##
## De cima para baixo: resumo (`AlbumSummary`: fotos x/y, barra e os quatro selos de nível), cartas para abrir (`AlbumSealed`),
## seções numa linha só (`NotebookTab_<seção>`, rola de lado), título da seção (`AlbumTitleRow`) e a grade de cartas
## (`AlbumLane`, `AlbumGrid`, `AlbumCard_<id>`). A carta tocada abre o `CardViewer`; a que falta abre a dica (`AlbumView.hint_popover`).
## Os dados vêm do `GameState`/`AlbumView`; nenhuma regra mora aqui. Nó raiz: `AlbumScreen`.

const INK := CookV2.INK
const SOFT := CookV2.INK_SOFT
const NO_TEXT := Color(0, 0, 0, 0)
const LANE := CookLane.LANE
const SUMMARY_H := 44.0
const SEALED_H := 56.0
const FILTER_H := 30.0
const TITLE_H := 30.0
const STORY_W := 92.0
const ROW_GAP := 6.0
const COLUMNS := 3
const COL_GAP := 6.0
const LIST_TOP := 4.0

static var _current: AlbumPanel

var section := "all"
var geo: CookV2.Geo
var closing := false

var _host: Control
var _layer: Control
var _content: Control
var _catcher: Control
var _blocked_main: Node
var _world_bar: CanvasItem
var _world_bar_was := false
var _layout_key := ""
var _sig := ""
var _grid_lane: CookLane
var _offsets: Dictionary = {}
var _filter_scroll: CookScroll
var _filter_fades: Array[TextureRect] = []


# --- Abrir / fechar ------------------------------------------------------------------------------

## Abre o álbum (um só por vez; fecha o fogão, o livro, o caderninho e qualquer folha). `spec` = id da seção ("all", "story"...).
static func open(spec: String = "") -> AlbumPanel:
	var tree := Engine.get_main_loop() as SceneTree
	var host := tree.root.find_child("Main", true, false) as Control
	if host == null:
		return null
	if is_instance_valid(_current):
		_current.close(true)
	CookPanel.close_current(true)
	RecipeBookPanel.close_current(true)
	NotebookPanel.close_current(true)
	FramePanel.close_current(true)
	ActionTray.close_current(true)
	Events.sheet_close_requested.emit()
	var panel := AlbumPanel.new()
	panel.name = "AlbumScreen"
	_current = panel
	panel._seed(spec)
	panel._build(host)
	return panel


static func current() -> AlbumPanel:
	return _current if is_instance_valid(_current) and not _current.closing else null


static func close_current(immediate: bool = false) -> void:
	var panel := current()
	if panel != null:
		panel.close(immediate)


func close(immediate: bool = false) -> void:
	if closing:
		return
	closing = true
	if _current == self:
		_current = null
	for pair: Array in [[Events.state_changed, _on_state], [Events.sheet_requested, _on_sheet], [Events.sheet_close_requested, _on_sheet_close], [Events.world_requested, _on_world]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])
	if is_instance_valid(_host) and _host.resized.is_connected(_apply_layout):
		_host.resized.disconnect(_apply_layout)
	if is_instance_valid(_blocked_main):
		_blocked_main.call("set_row2_blocker", "album", false)
	if is_instance_valid(_world_bar) and _world_bar_was:
		_world_bar.visible = true
	_world_bar = null
	if is_instance_valid(_host):
		var pop := _host.get_node_or_null("PopoverCatcher")
		if pop != null:
			pop.queue_free()  # a dica de uma carta faltante não fica solta depois que o álbum fecha
	if is_instance_valid(_catcher):
		_catcher.queue_free()
	if immediate or Motion.reduced or not is_inside_tree():
		if get_parent() != null:
			get_parent().remove_child(self)  # sai da árvore já: o nome "AlbumScreen" fica livre para o próximo painel
		queue_free()
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, Motion.POP_OUT)
	tween.tween_callback(queue_free)


func _exit_tree() -> void:
	if _current == self:
		_current = null
	if is_instance_valid(_catcher):
		_catcher.queue_free()


## A ajuda de um material aberta pela carta não fecha o álbum; qualquer outra folha, sim.
func _on_sheet(_title: String, _content_node: Control) -> void:
	if CardViewer.is_open():
		return
	close(true)


func _on_sheet_close() -> void:
	close(true)


func _on_world(_world: String, _place: String) -> void:
	close(true)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE and not CardViewer.is_open():
		close()
		get_viewport().set_input_as_handled()


func _seed(spec: String) -> void:
	var ids: Array[String] = ["all"]
	for entry: Dictionary in Database.album_sections():
		ids.append(str(entry.id))
	section = spec if spec in ids else ("all" if AlbumView.last_section == "" or not (AlbumView.last_section in ids) else AlbumView.last_section)
	if spec == "":
		section = "all"
	AlbumView.last_section = section


func _build(host: Control) -> void:
	_host = host
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 4
	z_as_relative = false
	_catcher = CookV2.make_catcher(host, "AlbumCatcher", func() -> void: close())
	host.add_child(self)
	_apply_layout()
	host.resized.connect(_apply_layout)
	GameState.note_album_section(section)  # abrir a tela conta como visita (avisos, segredos de tricks/sleep)
	Events.state_changed.connect(_on_state)
	Events.sheet_requested.connect(_on_sheet)
	Events.sheet_close_requested.connect(_on_sheet_close)
	Events.world_requested.connect(_on_world)
	if host.has_method("set_row2_blocker"):
		_blocked_main = host
		host.call("set_row2_blocker", "album", true)  # a linha 2 do HUD dá lugar ao álbum
	_world_bar = host.find_child("WorldBar", true, false) as CanvasItem
	if _world_bar != null:
		_world_bar_was = _world_bar.visible
		_world_bar.visible = false
	if not Motion.reduced:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.14)
	AlbumTutorial.maybe_start.call_deferred()


func _plain(node_name: String, pos: Vector2, new_size: Vector2) -> Control:
	var node := Control.new()
	node.name = node_name
	node.position = pos
	node.size = new_size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## Rótulo da fonte da madeira: 12 px no mínimo e nunca encolhe (falta de espaço = mais linhas).
func _t(parent: Node, value: String, rect: Rect2, px: int, color: Color = INK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, lines: int = 1, node_name: String = "") -> Label:
	var use_px := maxi(px, 12)
	return CookV2.txt(parent, value, rect, use_px, color, align, use_px, lines, NO_TEXT, 0, node_name)


# --- Montagem --------------------------------------------------------------------------------

func _apply_layout() -> void:
	if closing or not is_instance_valid(_host):
		return
	var g := CookV2.shell_geo(_host)
	if g.key == _layout_key:
		return
	_layout_key = g.key
	geo = g
	position = Vector2.ZERO
	size = _host.size
	if is_instance_valid(_layer):
		remove_child(_layer)
		_layer.queue_free()
	_layer = _plain("Album", Vector2.ZERO, size)
	add_child(_layer)
	CookV2.build_frame(_layer, g, "Álbum")
	_content = null
	_rebuild_content()
	CookV2.build_close(_layer, g, func() -> void: close())


func _rebuild_content() -> void:
	if geo == null or _layer == null:
		return
	if is_instance_valid(_grid_lane):
		_offsets[section] = _grid_lane.scroll.offset
	if is_instance_valid(_content):
		_layer.remove_child(_content)
		_content.queue_free()
	_content = _plain("AlbumContent", Vector2.ZERO, size)
	_layer.add_child(_content)
	_layer.move_child(_content, 2)  # depois do fundo e da moldura, antes do X
	var g := geo
	var y := g.cream_top + 6.0
	_summary(Rect2(g.ix0, y, g.iw, SUMMARY_H))
	y += SUMMARY_H + ROW_GAP
	var sealed := _sealed_ids()
	if not sealed.is_empty():
		_sealed_card(Rect2(g.ix0, y, g.iw, SEALED_H), sealed)
		y += SEALED_H + ROW_GAP
	_filters(y)
	y += FILTER_H + ROW_GAP
	_title_row(Rect2(g.ix0, y, g.iw, TITLE_H))
	y += TITLE_H + 2.0
	_grid(y, g.cream_bot - 6.0)
	_sig = _signature()


## O que o álbum mostra, em uma linha: se mudar, a tela é refeita (e só então).
func _signature() -> String:
	var parts: Array[String] = [section, str(GameState.photo_count()), str(GameState.photo_alerts_enabled())]
	for id: String in GameState.album.photos:
		var entry: Dictionary = GameState.album.photos[id]
		parts.append("%s:%s:%s:%s:%s" % [id, entry.get("seen", false), GameState.photo_sealed(id), GameState.photo_shown_rarity(id), GameState.photo_variants(id).size()])
	return "|".join(PackedStringArray(parts))


func _on_state() -> void:
	if closing or not is_inside_tree():
		return
	if _signature() != _sig:
		_rebuild_content()


# --- Resumo --------------------------------------------------------------------------------------

func _summary(rect: Rect2) -> void:
	var stats := AlbumView.summary("all")
	var card := _plain("AlbumSummary", rect.position, rect.size)
	card.set_meta("counts", stats)
	_content.add_child(card)
	CookV2.box(card, "tray", Rect2(Vector2.ZERO, rect.size), 64, rect.size.y / 189.0, "Art")
	CookV2.contained(card, "tab_on", Vector2(25, rect.size.y / 2.0), 36.0, "Disc")
	CookV2.picture(card, CodexUi.tex("icon_album"), Vector2(25, rect.size.y / 2.0 + 1.0), Vector2(26, 26), "AlbumIcon")
	var left := 50.0
	var right := rect.size.x - 12.0
	var title := _t(card, "Fotos %d/%d" % [int(stats.taken), int(stats.total)], Rect2(left, 3, 92, 20), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, 1, "AlbumTitle")
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Os quatro selos de nível com a quantidade de versões de cada um.
	var levels := _plain("AlbumLevels", Vector2(left + 96.0, 3), Vector2(right - left - 96.0, 20))
	levels.tooltip_text = "Versões %d/%d" % [int(stats.versions), int(stats.possible)]
	card.add_child(levels)
	var cell := levels.size.x / 4.0
	for level in range(1, 5):
		var cx := (level - 1) * cell
		var seal := TextureRect.new()
		seal.name = "LevelSeal_%d" % level
		seal.texture = load("res://assets/sprites/ui/album/frames/seal_%d.png" % level)
		seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		seal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seal.position = Vector2(cx, 2)
		seal.size = Vector2(16, 16)
		levels.add_child(seal)
		_t(levels, str(stats.levels[level]), Rect2(cx + 18.0, 0, cell - 18.0, 20), 12, INK, HORIZONTAL_ALIGNMENT_LEFT, 1, "AlbumLevelCount_%d" % level)
	var fraction := float(int(stats.taken)) / float(maxi(1, int(stats.total)))
	CookV2.progress_bar(card, Rect2(left, 27, right - left, 12), fraction, "AlbumBar")


# --- Cartas fechadas -----------------------------------------------------------------------------

## Fotos fechadas da seção mostrada (todas na aba "Todas").
func _sealed_ids() -> Array[String]:
	var result: Array[String] = []
	for id: String in GameState.sealed_photos():
		var photo_section := str(Database.photo(id).section)
		if photo_section in Database.album.active_sections and (section == "all" or photo_section == section):
			result.append(id)
	return result


func _sealed_card(rect: Rect2, ids: Array[String]) -> void:
	var amount := 0
	for id: String in ids:
		amount += GameState.photo_sealed(id)
	var card := _plain("AlbumSealed", rect.position, rect.size)
	_content.add_child(card)
	CookV2.box(card, "card_on", Rect2(Vector2.ZERO, rect.size), 40, 0.30, "Art")
	var stack := _plain("SealedStack", Vector2(12, 10), Vector2(54, 38))
	card.add_child(stack)
	var layers := mini(amount, 3)
	for i in layers:
		var back := AlbumView.back(34.0)
		back.position = Vector2(6.0 * (layers - 1 - i) + 4.0, 3.0 + 2.0 * i)
		back.rotation_degrees = (layers - 1 - i) * -4.0 if layers > 1 else 0.0
		stack.add_child(back)
	var button_w := 92.0
	_t(card, "%d %s para abrir" % [amount, "foto" if amount == 1 else "fotos"], Rect2(70, 0, rect.size.x - 70.0 - button_w - 18.0, rect.size.y), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, 2, "SealedText")
	var first := ids[0]
	var button := BagUi.plain_button(AlbumView.open_photo.bind(first))
	button.name = "AlbumOpenSealed"
	button.custom_minimum_size = Vector2(button_w, 44)
	button.position = Vector2(rect.size.x - button_w - 8.0, (rect.size.y - 44.0) / 2.0)
	button.size = Vector2(button_w, 44)
	button.focus_mode = Control.FOCUS_NONE
	card.add_child(button)
	CookV2.box(button, "button_green", Rect2(Vector2.ZERO, button.size), 57, 44.0 / 111.0, "Art")
	var label := CookV2.txt(button, "Abrir", Rect2(6, 0, button_w - 12.0, 44), 14, CookV2.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 14, 1, CookV2.GREEN_OUTLINE, 2, "Text")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


# --- Seções (uma linha só) -------------------------------------------------------------------------

## Seções com cartas para ver (foto nova ou carta fechada): pontinho no segmento.
func _alerts() -> Dictionary:
	var result: Dictionary = {}
	if not GameState.photo_alerts_enabled():
		return result
	for id: String in GameState.photos_unseen():
		result[str(Database.photo(id).section)] = true
	for id: String in GameState.sealed_photos():
		result[str(Database.photo(id).section)] = true
	return result


func _filters(y: float) -> void:
	var g := geo
	var options: Array[Dictionary] = [{"id": "all", "text": "Todas"}]
	for entry: Dictionary in Database.album_sections():
		options.append({"id": str(entry.id), "text": str(entry.name)})
	var alerts := _alerts()
	var any_alert := not alerts.is_empty()
	for option: Dictionary in options:
		option["alert"] = any_alert if option.id == "all" else alerts.has(option.id)
	var avail := g.iw
	var holder := _plain("AlbumSections", Vector2(g.ix0, y), Vector2(avail, FILTER_H))
	_content.add_child(holder)
	CookV2.box(holder, "filter", Rect2(0, 0, avail, FILTER_H), 50, FILTER_H / 96.0, "Track")
	var widths: Array[float] = []
	var total := 0.0
	for option: Dictionary in options:
		var w := maxf(56.0, CookPanel.text_width(str(option.text), 13) + 24.0)
		widths.append(w)
		total += w
	var scrolls := total > avail
	var seg_w: Array[float] = []
	for i in options.size():
		seg_w.append(widths[i] if scrolls else avail / options.size())
	var inner: Control = holder
	_filter_scroll = null
	if scrolls:
		var scroll := CookScroll.new()
		scroll.name = "AlbumSectionScroll"
		scroll.vertical = false
		scroll.size = Vector2(avail, FILTER_H)
		scroll.content.size = Vector2(total, FILTER_H)
		holder.add_child(scroll)
		_filter_scroll = scroll
		inner = scroll.content
		var track := Color8(249, 226, 195)
		var fades: Array[TextureRect] = []
		for side in 2:
			var gradient := Gradient.new()
			gradient.set_color(0, track if side == 0 else Color(track, 0.0))
			gradient.set_color(1, Color(track, 0.0) if side == 0 else track)
			var texture := GradientTexture2D.new()
			texture.gradient = gradient
			texture.fill_from = Vector2(0, 0)
			texture.fill_to = Vector2(1, 0)
			texture.width = 16
			texture.height = 4
			var fade := TextureRect.new()
			fade.name = "SectionFadeLeft" if side == 0 else "SectionFadeRight"
			fade.texture = texture
			fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			fade.stretch_mode = TextureRect.STRETCH_SCALE
			fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fade.size = Vector2(22, FILTER_H - 8.0)
			fade.position = Vector2(0.0 if side == 0 else avail - 22.0, 4)
			holder.add_child(fade)
			fades.append(fade)
		_filter_fades = fades
		scroll.scrolled.connect(_sync_fades)
		_sync_fades.call_deferred()
	var x := 0.0
	var selected := Rect2()
	for j in options.size():
		if str(options[j].id) == section:
			var rect := Rect2(x, 0, seg_w[j], FILTER_H)
			CookV2.box(inner, "filter_on", rect, 50, FILTER_H / 96.0, "On")
			selected = rect
		x += seg_w[j]
	x = 0.0
	for j in options.size():
		var option: Dictionary = options[j]
		var id := str(option.id)
		var on := id == section
		var rect := Rect2(x, 0, seg_w[j], FILTER_H)
		_t(inner, str(option.text), Rect2(rect.position.x + 3.0, 0, rect.size.x - 6.0, FILTER_H), 13, INK if on else SOFT, HORIZONTAL_ALIGNMENT_CENTER, 1, "Text%d" % j)
		if j > 0 and str(options[j - 1].id) != section and id != section:
			var line := ColorRect.new()
			line.name = "Line%d" % j
			line.color = CookV2.LINE
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.position = Vector2(rect.position.x - 0.5, 8)
			line.size = Vector2(1, 14)
			inner.add_child(line)
		if bool(option.alert):
			CookV2.contained(inner, "alert", Vector2(rect.end.x - 7.0, 7.0), 10.0, "NewBadge")
		var node := Control.new()
		node.name = "NotebookTab_" + id
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.position = rect.position
		node.size = rect.size
		node.set_meta("selected", on)
		node.set_meta("on_tap", _pick_section.bind(id))
		inner.add_child(node)
		if not scrolls:
			CookV2.tap_target(node, _pick_section.bind(id))
		x += seg_w[j]
	if scrolls and selected.has_area():
		_filter_scroll.scroll_to_show(selected, false)


func _sync_fades() -> void:
	if not is_instance_valid(_filter_scroll) or _filter_fades.size() < 2 or not is_instance_valid(_filter_fades[0]) or not is_instance_valid(_filter_fades[1]):
		return
	_filter_fades[0].visible = _filter_scroll.offset > 1.0
	_filter_fades[1].visible = _filter_scroll.offset < _filter_scroll.max_offset() - 1.0


func _pick_section(id: String) -> void:
	if id == section:
		return
	if is_instance_valid(_grid_lane):
		_offsets[section] = _grid_lane.scroll.offset
	section = id
	AlbumView.last_section = id
	_rebuild_content()
	GameState.note_album_section(id)


# --- Título da seção -----------------------------------------------------------------------------

func _title_row(rect: Rect2) -> void:
	var stats := AlbumView.summary(section)
	var done := AlbumView.section_done(section)
	var name_text := "Todas"
	for entry: Dictionary in Database.album_sections():
		if str(entry.id) == section:
			name_text = str(entry.name)
	var row := _plain("AlbumTitleRow", rect.position, rect.size)
	_content.add_child(row)
	var count_text := "%d/%d" % [int(stats.taken), int(stats.total)]
	var pill_w := CookPanel.text_width(count_text, 12) + 22.0
	_t(row, name_text, Rect2(4, 0, rect.size.x - pill_w - 14.0 - (STORY_W + 8.0 if section == "all" else 0.0), rect.size.y), 15, INK, HORIZONTAL_ALIGNMENT_LEFT, 1, "SectionName")
	var pill := _plain("SectionCount", Vector2(rect.size.x - pill_w - 4.0, (rect.size.y - 20.0) / 2.0), Vector2(pill_w, 20.0))
	pill.set_meta("complete", done)
	row.add_child(pill)
	CookV2.box(pill, "pill_ok" if done else "pill_gold", Rect2(Vector2.ZERO, pill.size), 34 if done else 38, pill.size.y / (79.0 if done else 77.0), "Art")
	_t(pill, count_text, Rect2(0, 0, pill_w, pill.size.y), 12, CookV2.WHITE if done else INK, HORIZONTAL_ALIGNMENT_CENTER, 1, "PillText")
	if section == "all":
		# O livro da história mora aqui: os capítulos já vividos e os que faltam.
		CookV2.small_button(row, "AlbumStory", "Capítulos", Rect2(pill.position.x - STORY_W - 8.0, 0.0, STORY_W, rect.size.y), func() -> void: StoryBook.open())


# --- Grade de cartas -----------------------------------------------------------------------------

func _grid(top: float, bottom: float) -> void:
	var g := geo
	var grid_w := g.iw - LANE - 5.0
	var lane := CookLane.new()
	_content.add_child(lane)
	lane.setup(Rect2(g.ix0 - 4.0, top - 4.0, grid_w + 8.0, bottom - top + 4.0), g.ix1 - LANE / 2.0, 100.0, "Album")
	_grid_lane = lane
	var card_w := floorf((grid_w - COL_GAP * (COLUMNS - 1)) / COLUMNS)
	var y := LIST_TOP
	if section == "all":
		var shown := 0
		for entry: Dictionary in Database.album_sections():
			var ids: Array[String] = []
			for photo: Dictionary in Database.album.photos:
				if str(photo.section) == str(entry.id) and GameState.album.has_photo(str(photo.id)):
					ids.append(str(photo.id))
			if ids.is_empty():
				continue
			shown += ids.size()
			var header := _plain("AlbumGroup_" + str(entry.id), Vector2(4, y), Vector2(grid_w, 22))
			lane.content.add_child(header)
			var mark := CookV2.picture(header, UiKit.ui_icon(str(entry.icon)), Vector2(10, 11), Vector2(16, 16), "GroupIcon")
			mark.texture_filter = UiKit.filter_for(mark.texture)
			_t(header, str(entry.name), Rect2(24, 0, grid_w - 28.0, 22), 13, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 1, "AlbumGroupHeader")
			y += 24.0
			y = _cards(lane.content, ids, y, card_w, grid_w)
		if shown == 0:
			var empty := _t(lane.content, "Ainda não há fotos. Elas chegam enquanto o Tiro vive!", Rect2(4, y + 8.0, grid_w, 40), 13, SOFT, HORIZONTAL_ALIGNMENT_CENTER, 2, "AlbumEmpty")
			empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
			y += 56.0
	else:
		y = _near(lane.content, y, grid_w)
		var ids: Array[String] = []
		for entry: Dictionary in Database.album.photos:
			if str(entry.section) == section:
				ids.append(str(entry.id))
		y = _cards(lane.content, ids, y, card_w, grid_w)
	var milestones := GameState.album_milestones("" if section == "all" else section)
	var rare: Dictionary = milestones.rare
	if not rare.is_empty():
		var text := "Mais %d Rara%s para o próximo prêmio" % [rare.left, "s" if int(rare.left) > 1 else ""]
		var lines := CookV2.line_count(text, grid_w - 8.0, 12)
		_t(lane.content, text, Rect2(4, y + 4.0, grid_w - 8.0, 16.0 * lines), 12, SOFT, HORIZONTAL_ALIGNMENT_CENTER, lines, "NextMilestone")
		y += 16.0 * lines + 10.0
	lane.finish(y + 4.0)
	lane.scroll.move_to(float(_offsets.get(section, 0.0)))
	lane.sync()


## "Quase lá": fotos da seção com progresso real e destino; uma linha com o texto e o "Ir" amarelo.
func _near(content: Control, y: float, grid_w: float) -> float:
	var near := AlbumView.near_entries(section)
	if near.is_empty():
		return y
	var holder := _plain("AlbumNear", Vector2(4, y), Vector2(grid_w, 10))
	content.add_child(holder)
	var cy := 0.0
	_t(holder, "Quase lá", Rect2(0, cy, grid_w, 20), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, 1, "NearTitle")
	cy += 22.0
	for entry: Dictionary in near:
		var line := str(entry.text)
		if int(entry.need) > 0:
			line += " · %d/%d" % [entry.have, entry.need]
		var text_w := grid_w - 72.0
		var lines := CookV2.line_count(line, text_w, 12)
		var height := maxf(32.0, 15.0 * lines)
		var label := _t(holder, line, Rect2(0, cy, text_w, height), 12, INK, HORIZONTAL_ALIGNMENT_LEFT, lines, "NearText")
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		CookV2.small_button(holder, "AlbumNearGo_" + str(entry.id), "Ir", Rect2(grid_w - 64.0, cy + (height - 32.0) / 2.0, 64, 32), Places.go.bind(entry.go), false, true)
		cy += height + 4.0
	holder.size.y = cy
	return y + cy + 6.0


## Cartas em colunas; a altura de cada linha é a da legenda mais comprida dela (nunca cortada). Devolve o y seguinte.
func _cards(content: Control, ids: Array[String], y: float, card_w: float, grid_w: float) -> float:
	var grid := _plain("AlbumGrid", Vector2(4, y), Vector2(grid_w, 10))
	content.add_child(grid)
	var cy := 0.0
	var index := 0
	while index < ids.size():
		var row: Array[String] = []
		var lines := 1
		for i in COLUMNS:
			if index + i >= ids.size():
				break
			row.append(ids[index + i])
			lines = maxi(lines, CookV2.line_count(_caption(ids[index + i]), card_w - 4.0, 12))
		lines = mini(lines, 3)
		var height := card_w + 4.0 + 15.0 * lines
		for i in row.size():
			var card := _photo_card(row[i], card_w, lines)
			card.position = Vector2(i * (card_w + COL_GAP), cy)
			grid.add_child(card)
		cy += height + 6.0
		index += COLUMNS
	grid.size.y = cy
	return y + cy


func _caption(id: String) -> String:
	return "???" if AlbumView.secret_hidden(id) else str(Database.photo(id).title)


## Uma carta da grade: foto (ou verso/silhueta), legenda de até 3 linhas, selo "Nova" e, na que falta, a bolinha "?" da dica.
func _photo_card(id: String, width: float, lines: int) -> Control:
	var taken := GameState.album.has_photo(id)
	var card := _plain("AlbumCard_" + id, Vector2.ZERO, Vector2(width, width + 4.0 + 15.0 * lines))
	card.set_meta("photo", id)
	card.set_meta("level", GameState.photo_shown_rarity(id))
	card.set_meta("on_tap", _tap_card.bind(id, card))
	var preview := AlbumView.preview(id, width)
	preview.position = Vector2.ZERO
	card.add_child(preview)
	var caption := _caption(id)
	var label := _t(card, caption, Rect2(2, width + 3.0, width - 4.0, 15.0 * lines), 12, INK, HORIZONTAL_ALIGNMENT_CENTER, lines, "AlbumCaption")
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if not taken:
		# Faltante: só a bolinha de madeira com "?" no canto; a dica abre num balãozinho ao tocar.
		var mark := CookV2.picture(card, load(HomeUi.DIR + "map_disc.png") as Texture2D, Vector2(width - 17.0, width - 17.0), Vector2(28, 28), "HintMark")
		var question := _t(mark, "?", Rect2(Vector2.ZERO, mark.size), 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 1, "Question")
		question.mouse_filter = Control.MOUSE_FILTER_IGNORE
	elif GameState.photo_alerts_enabled() and (GameState.photo_sealed(id) > 0 or not bool(GameState.album.photos[id].get("seen", false))):
		var ribbon := CookV2.box(card, "ribbon_new", Rect2(-3, 4, 50, 20), 0, 20.0 / 127.0, "NewBadge")
		_t(ribbon, "Nova", Rect2(8, 1, 34, 14), 12, CookV2.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 1, "NewText")
	if taken and GameState.photo_styles_complete(id):
		var pill := CookV2.box(card, "pill_gold", Rect2(width - 36.0, width - 24.0, 32, 18), 38, 18.0 / 77.0, "StylesComplete")
		_t(pill, "4/4", Rect2(0, 0, 32, 18), 12, INK, HORIZONTAL_ALIGNMENT_CENTER, 1, "StylesText")
	return card


func _tap_card(id: String, card: Control) -> void:
	if GameState.album.has_photo(id):
		AlbumView.open_photo(id)
		return
	if AlbumView.hint_popover(id, card) != null:
		return
	Events.sheet_requested.emit(str(Database.photo(id).title), AlbumView.secret_detail(id))
