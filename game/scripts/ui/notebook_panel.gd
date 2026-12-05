class_name NotebookPanel
extends Control
## Caderninho do Tiro no molde do Livro de receitas v2 e do fogão v2 (refeito em 03/12/2026): a mesma moldura de madeira entre a
## linha 1 do HUD e a tábua de abas, a mesma coluna de conteúdo (`g.ix0`..`g.ix1`) e as mesmas peças `cv_*` (`CookV2`). Não é uma
## folha (`Sheet`): é um Control filho da casca (`Main`), z 4 absoluto (abaixo do HUD e das abas), com a linha 2 do HUD e a pílula do
## mundo escondidas enquanto aberto. Toque fora, X, Esc, abrir outra folha, trocar de aba ou viajar fecham.
##
## De cima para baixo: fileira de seções (`NotebookTabs`, `NotebookTab_<seção>`), um cartão de cabeçalho curto quando a seção tem
## (`NotebookHeader`: Crescer e Truques), a faixa de filtros numa linha só (`NotebookFilters`, `NotebookTab_<filtro>`) e o conteúdo,
## que ocupa o resto da altura (`NotebookGrid` com `NotebookScroll`/`NotebookBar`). Por cima, o detalhe (`NotebookDim` + tábua
## `NotebookDetail`) sobe dentro do caderninho sem trocar de tela. Missões e Tutoriais usam corpos prontos (`WeekStoryUi`,
## `WeekTutorial`) numa rolagem comum. Os dados vêm de `CodexSections.view` e do `GameState`; nenhuma regra mora aqui.
##
## Nós para teste: `PetNotebook` (esta), `Notebook` (camada), `NotebookTabs`, `NotebookTab_<id>` (metas `selected`, `locked`),
## `NotebookFilters`, `NotebookHeader`, `NotebookGrid`, cartões com o nome do tile (`Resource_`, `Station_`, `Crop_`, `Route_`,
## `Pillar_`, `Taste_`, `Equip_`, `Find_`, `Friend_`, `Fish_`, `Trick_`...), `NotebookDim`, `NotebookDetail` (`DetailTitle`,
## `DetailChips`, `DetailLink_<i>`, `ManualGo_*`, `FishGo`, `FishRuler`...) e `NotebookDetailClose`.

const INK := CookV2.INK
const SOFT := CookV2.INK_SOFT
const WARN := CookV2.RIBBON_OUTLINE
const NO_TEXT := Color(0, 0, 0, 0)
const LANE := CookLane.LANE
const HEADER_H := 44.0
const FILTER_H := 30.0
const ROW_GAP := 6.0
const LIST_TOP := 6.0
const CARD_GAP := 6.0
const TITLE_H := 24.0
const TUTORIALS_W := 78.0  # botão "Tutoriais" ao lado dos filtros de Recursos

static var _current: NotebookPanel
static var last_section := "resources"
static var filters: Dictionary = {}

var section := "resources"
var filter := ""
var mode := "notebook"  # "notebook" | "tutorials"
var detail_kind := ""
var detail_id := ""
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
var _built := false
var _model: Dictionary = {}
var _body_model: Dictionary = {"scroll": 0}
var _grid_lane: CookLane
var _sheet_lane: CookLane
var _grid_offset := 0.0
var _sheet_offset := 0.0
var _detail_slack := 0.0
var _tabs_y := 0.0
var _tabs_scroll: CookScroll
var _tabs_step := 0.0
var _filter_scroll: CookScroll
var _filter_fades: Array[TextureRect] = []


# --- Abrir / fechar ------------------------------------------------------------------------------

## Abre o caderninho como tela (um só por vez; fecha o fogão, o livro e qualquer folha). `spec` = "<seção>", "<seção>:<filtro>" ou
## "tutorials". Devolve o painel, ou null sem a casca.
static func open(spec: String = "resources") -> NotebookPanel:
	var tree := Engine.get_main_loop() as SceneTree
	var host := tree.root.find_child("Main", true, false) as Control
	if host == null:
		return null
	if is_instance_valid(_current):
		_current.close(true)
	CookPanel.close_current(true)
	RecipeBookPanel.close_current(true)
	FramePanel.close_current(true)
	ActionTray.close_current(true)
	Events.sheet_close_requested.emit()
	var panel := NotebookPanel.new()
	panel.name = "PetNotebook"
	panel._seed(spec)
	_current = panel
	panel._build(host)
	return panel


## Painel solto (sem casca, toque fora nem sinais): é o que `PetNotebook.panel` devolve; monta-se ao entrar na árvore.
static func make(spec: String = "resources") -> NotebookPanel:
	var panel := NotebookPanel.new()
	panel.name = "PetNotebook"
	panel._seed(spec)
	return panel


static func current() -> NotebookPanel:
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
		_blocked_main.call("set_row2_blocker", "notebook", false)
	if is_instance_valid(_world_bar) and _world_bar_was:
		_world_bar.visible = true
	_world_bar = null
	if is_instance_valid(_catcher):
		_catcher.queue_free()
	if immediate or Motion.reduced or not is_inside_tree():
		if get_parent() != null:
			get_parent().remove_child(self)  # sai da árvore já: o nome "PetNotebook" fica livre para o próximo painel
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


func _on_sheet(_title: String, _content_node: Control) -> void:
	close(true)


func _on_sheet_close() -> void:
	close(true)


func _on_world(_world: String, _place: String) -> void:
	close(true)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE:
		if detail_kind != "":
			close_detail()
		else:
			close()
		get_viewport().set_input_as_handled()


func _seed(spec: String) -> void:
	if spec == "tutorials":
		mode = "tutorials"
		section = "tutorials"
		return
	var parsed := PetNotebook._parse(spec)
	section = parsed[0]
	if parsed[1] != "":
		filters[section] = parsed[1]
	var entries := PetNotebook.tabs()
	if not entries.any(func(entry: Dictionary) -> bool: return str(entry.id) == section):
		section = "resources"
	last_section = section


func _build(host: Control) -> void:
	_host = host
	_setup_control()
	_catcher = CookV2.make_catcher(host, "NotebookCatcher", func() -> void: close())
	host.add_child(self)
	_built = true
	_apply_layout()
	host.resized.connect(_apply_layout)
	Events.state_changed.connect(_on_state)
	Events.sheet_requested.connect(_on_sheet)
	Events.sheet_close_requested.connect(_on_sheet_close)
	Events.world_requested.connect(_on_world)
	if host.has_method("set_row2_blocker"):
		_blocked_main = host
		host.call("set_row2_blocker", "notebook", true)
	_world_bar = host.find_child("WorldBar", true, false) as CanvasItem
	if _world_bar != null:
		_world_bar_was = _world_bar.visible
		_world_bar.visible = false
	if not Motion.reduced:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.14)


func _setup_control() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 4
	z_as_relative = false


func _ready() -> void:
	if _built:
		return
	# Painel solto: usa a janela inteira como tela.
	_built = true
	_setup_control()
	_apply_layout()


func _screen_size() -> Vector2:
	if is_instance_valid(_host):
		return _host.size
	return Vector2((Engine.get_main_loop() as SceneTree).root.size)


func _geo() -> CookV2.Geo:
	if is_instance_valid(_host):
		return CookV2.shell_geo(_host)
	var root := (Engine.get_main_loop() as SceneTree).root
	var screen := Vector2(root.size)
	var tab_art := root.find_child("TabBarArt", true, false) as Control
	var art_top := tab_art.get_global_rect().position.y if tab_art != null else screen.y - 104.0
	return CookV2.geo(screen.x, Hud.ROW2_TOP - 3.0, art_top - CookV2.TAB_LIFT)


# --- Montagem --------------------------------------------------------------------------------

func _apply_layout() -> void:
	if closing or not _built:
		return
	var g := _geo()
	if g.key == _layout_key:
		return
	_layout_key = g.key
	geo = g
	position = Vector2.ZERO
	size = _screen_size()
	if is_instance_valid(_layer):
		remove_child(_layer)
		_layer.queue_free()
	_layer = _plain("Notebook", Vector2.ZERO, size)
	add_child(_layer)
	CookV2.build_frame(_layer, g, "Tutoriais" if mode == "tutorials" else "Caderninho")
	_content = null
	_rebuild_content()
	CookV2.build_close(_layer, g, func() -> void: close())


func _plain(node_name: String, pos: Vector2, new_size: Vector2) -> Control:
	var node := Control.new()
	node.name = node_name
	node.position = pos
	node.size = new_size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


const MIN_PX := 12


func _t(parent: Node, value: String, rect: Rect2, px: int, color: Color = INK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, min_px: int = 11, lines: int = 1, node_name: String = "") -> Label:
	# Legibilidade (pedido do Vitor): nada abaixo de 12 px e a fonte NUNCA encolhe para caber; falta de espaço = mais linhas/colunas.
	var use_px := maxi(px, MIN_PX)
	return CookV2.txt(parent, value, rect, use_px, color, align, use_px, lines, NO_TEXT, 0, node_name)


## O que a vista mostra (seção + filtro): `CodexSections.view`, com o filtro lembrado por seção.
func _view() -> Dictionary:
	var result := CodexSections.view(section, str(filters.get(section, "")), _model)
	filter = str(result.get("filter", ""))
	filters[section] = filter
	var foot: Variant = result.get("foot")
	if foot is Control:  # o botão verde do rodapé não existe mais aqui: o cabeçalho/link faz o papel
		(foot as Control).free()
		result.erase("foot")
	return result


## Linhas, conteúdo e detalhe (a moldura e o X ficam). Guarda a rolagem antes e a devolve depois.
func _rebuild_content() -> void:
	if geo == null or _layer == null:
		return
	_capture_offsets()
	if is_instance_valid(_content):
		_layer.remove_child(_content)
		_content.queue_free()
	_content = _plain("NotebookContent", Vector2.ZERO, size)
	_layer.add_child(_content)
	_layer.move_child(_content, 2)  # depois do fundo e da moldura, antes do X
	var g := geo
	var y := g.cream_top + 6.0
	if mode == "tutorials":
		_tabs_y = y
		_body_area(y + 4.0, g.cream_bot - 6.0, WeekTutorial.manual_body(_body_model, _rebuild_content), "TutorialManualHolder")
		_sig = _signature({})
		return
	_tabs_y = y
	_section_tabs(y)
	y += CookV2.Geo.DISC + 20.0 + 4.0
	if section == "missions":
		_body_area(y, g.cream_bot - 6.0, WeekStoryUi.lines_body(_body_model, _rebuild_content), "NotebookMissionHolder")
		_sig = _signature({})
		if detail_kind != "":
			_sheet()
		return
	var view := _view()
	var header := _header_spec()
	if not header.is_empty():
		_header(Rect2(g.ix0, y, g.iw, HEADER_H), header)
		y += HEADER_H + ROW_GAP
	var options: Array = view.get("filters", [])
	if options.size() > 1:
		_filters(y, options)
		y += FILTER_H + 8.0
	_grid(y, g.cream_bot - 6.0, view)
	if detail_kind != "":
		_sheet()
	_sig = _signature(view)


func _capture_offsets() -> void:
	if is_instance_valid(_grid_lane):
		_grid_offset = _grid_lane.scroll.offset
	if is_instance_valid(_sheet_lane):
		_sheet_offset = _sheet_lane.scroll.offset


## O que o caderninho mostra, em uma linha: se mudar, a tela é refeita (e só então).
func _signature(view: Dictionary) -> String:
	var parts: Array[String] = [section, filter, detail_kind, detail_id, str(GameState.content_day())]
	for entry: Dictionary in PetNotebook.tabs():
		parts.append("%s:%s" % [entry.id, entry.alert])
	for block: Dictionary in view.get("blocks", []):
		parts.append("%s|%s" % [block.get("title", ""), block.get("count", "")])
		for tile: Dictionary in block.get("tiles", []):
			parts.append("%s:%s:%s:%s:%s" % [tile.get("name", ""), tile.get("dim", false), tile.get("caption", ""), tile.get("count", ""), tile.get("mark", "")])
		for line: String in block.get("lines", []):
			parts.append(line)
	if detail_kind == "item":
		parts.append(str(GameState.inventory.count(detail_id)))
	return "|".join(PackedStringArray(parts))


func _on_state() -> void:
	if closing or not is_inside_tree():
		return
	if mode == "tutorials" or section == "missions":
		return  # corpos prontos refazem-se sozinhos pelo próprio `refresh`
	var view := CodexSections.view(section, str(filters.get(section, "")), _model)
	var foot: Variant = view.get("foot")
	if foot is Control:
		(foot as Control).free()
	var stamp := _signature(view)
	if stamp != _sig:
		_rebuild_content()


func close_detail() -> void:
	detail_kind = ""
	detail_id = ""
	_sheet_offset = 0.0
	_rebuild_content()


func _open_detail(kind: String, id: String) -> void:
	detail_kind = kind
	detail_id = id
	_sheet_offset = 0.0
	_rebuild_content()


# --- Fileira de seções ---------------------------------------------------------------------------

func _section_icon(id: String) -> Texture2D:
	match id:
		"missions":
			return UiKit.ui_icon("tab_tasks")
		"resources", "stations", "growth", "collection", "tricks":
			return CodexUi.tex("icon_" + id)
	return CodexUi.tex("icon_resources")


func _section_tabs(y: float) -> void:
	var g := geo
	var entries := PetNotebook.tabs()
	var lay := CookV2.tab_layout(g, entries.size())
	_tabs_step = float(lay.step)
	var tabs := CookScroll.new()
	tabs.name = "NotebookTabs"
	tabs.vertical = false
	tabs.position = Vector2(g.ix0 - 3.0, y)
	tabs.size = Vector2(float(lay.avail) + 6.0, CookV2.Geo.DISC + 20.0)
	tabs.content.size = Vector2(6.0 + CookV2.Geo.DISC + float(entries.size() - 1) * _tabs_step, CookV2.Geo.DISC + 20.0)
	_content.add_child(tabs)
	_tabs_scroll = tabs
	var label_width := minf(maxf(_tabs_step, CookV2.Geo.DISC), 64.0) - 2.0
	for i in entries.size():
		var entry: Dictionary = entries[i]
		var id := str(entry.id)
		var card := CookV2.tab_card("NotebookTab_" + id, str(entry.text), _section_icon(id), "", false, id == section, label_width, 12)
		card.position = Vector2(3.0 + i * _tabs_step, 0)
		card.set_meta("on_tap", _pick_section.bind(id))
		if bool(entry.get("alert", false)):
			CookV2.contained(card, "alert", Vector2(CookV2.Geo.DISC - 7.0, 7.0), 16.0, "NewBadge")
		tabs.content.add_child(card)
	if entries.size() > int(lay.count):
		var arrow := CookV2.button(_content, "NotebookTabArrow", Rect2(g.ix1 - CookV2.Geo.ARROW, y + CookV2.Geo.DISC / 2.0 - CookV2.Geo.ARROW / 2.0, CookV2.Geo.ARROW, CookV2.Geo.ARROW), _scroll_tabs)
		CookV2.contained(arrow, "arrow", Vector2(CookV2.Geo.ARROW, CookV2.Geo.ARROW) / 2.0, CookV2.Geo.ARROW, "Art")
	var sel := entries.map(func(e: Dictionary) -> String: return str(e.id)).find(section)
	if sel > 0:  # a seção escolhida sempre à vista
		tabs.scroll_to_show(Rect2(3.0 + sel * _tabs_step, 0, CookV2.Geo.DISC, 10.0), false)


func _pick_section(id: String) -> void:
	if id == section and detail_kind == "":
		return
	section = id
	last_section = id
	detail_kind = ""
	detail_id = ""
	_grid_offset = 0.0
	_body_model = {"scroll": 0}
	_model = {}
	PetNotebook.visit(id)
	_rebuild_content()


## A seta ">" rola uma aba; no fim, volta ao começo.
func _scroll_tabs() -> void:
	if _tabs_scroll == null:
		return
	if _tabs_scroll.offset >= _tabs_scroll.max_offset() - 1.0:
		_tabs_scroll.scroll_to(0.0)
	else:
		_tabs_scroll.scroll_to(minf(_tabs_scroll.offset + _tabs_step, _tabs_scroll.max_offset()))


# --- Cabeçalho -----------------------------------------------------------------------------------

## Cartão curto abaixo das seções: Crescer (fase + idade + barra) e Truques (Caderno de truques).
func _header_spec() -> Dictionary:
	if section == "growth":
		var phase: Dictionary = Database.growth.phases[GameState.growth.phase_index()]
		return {"icon": HomeUi.head_texture(), "title": str(phase.name), "right": str(phase.age), "fraction": GrowthUi.fraction(GameState.growth_info()), "tap": GrowthUi.open, "name": "GrowthGo"}
	if section == "tricks":
		return {"icon": CodexUi.tex("icon_tricks"), "title": "Caderno de truques", "right": "", "fraction": -1.0, "tap": TrickUi.open_lessons, "name": "TricksGo"}
	return {}


func _header(rect: Rect2, spec: Dictionary) -> void:
	var card := _plain("NotebookHeader", rect.position, rect.size)
	card.set_meta("kind", str(spec.name))
	_content.add_child(card)
	CookV2.box(card, "tray", Rect2(Vector2.ZERO, rect.size), 64, rect.size.y / 189.0, "Art")
	CookV2.contained(card, "tab_on", Vector2(25, rect.size.y / 2.0), 36.0, "HeaderDisc")
	var icon: Texture2D = spec.icon
	CookV2.picture(card, icon, Vector2(25, rect.size.y / 2.0 + 1.0), Vector2(26, 26), "HeaderIcon")
	var left := 50.0
	var right := rect.size.x - 36.0
	var right_text := str(spec.right)
	var right_w := CookPanel.text_width(right_text, 12) + 6.0 if right_text != "" else 0.0
	var fraction := float(spec.fraction)
	var title_rect := Rect2(left, 4, right - left - right_w - 4.0, 18) if fraction >= 0.0 else Rect2(left, 0, right - left, rect.size.y)
	_t(card, str(spec.title), title_rect, 14, INK, HORIZONTAL_ALIGNMENT_LEFT, 12, 1, "HeaderTitle")
	if right_text != "":
		_t(card, right_text, Rect2(right - right_w, 5, right_w, 16), 12, SOFT, HORIZONTAL_ALIGNMENT_RIGHT, 11, 1, "HeaderRight")
	if fraction >= 0.0:
		CookV2.progress_bar(card, Rect2(left, 26, right - left, 12), fraction, "HeaderBar")
	var arrow := _plain("HeaderArrow", Vector2(rect.size.x - 31.0, rect.size.y / 2.0 - 11.0), Vector2(22, 22))
	card.add_child(arrow)
	CookV2.contained(arrow, "arrow", Vector2(11, 11), 22.0, "Art")
	CookV2.tap_target(card, spec.tap as Callable)


# --- Filtros -------------------------------------------------------------------------------------

## Faixa segmentada de uma linha só: até 3 filtros dividem a largura; mais que isso rola de lado (segmentos do tamanho do texto)
## e o escolhido fica sempre à vista. Recursos ganha o link "Tutoriais" no fim da linha.
func _filters(y: float, options: Array) -> void:
	var g := geo
	var avail := g.iw
	var with_manual := section == "resources"
	if with_manual:
		avail -= TUTORIALS_W + 6.0
		var manual := CookV2.small_button(_content, "NotebookTutorials", "Tutoriais", Rect2(g.ix1 - TUTORIALS_W, y, TUTORIALS_W, FILTER_H), func() -> void:
			PetNotebook.open("tutorials"), false, false)
		manual.set_meta("kind", "link")
	var holder := _plain("NotebookFilters", Vector2(g.ix0, y), Vector2(avail, FILTER_H))
	_content.add_child(holder)
	CookV2.box(holder, "filter", Rect2(0, 0, avail, FILTER_H), 50, FILTER_H / 96.0, "Track")
	var widths: Array[float] = []
	var total := 0.0
	for entry: Dictionary in options:
		var w := maxf(56.0, CookPanel.text_width(str(entry.text), 13) + 24.0)
		widths.append(w)
		total += w
	var scrolls := options.size() > 3 or total > avail
	var seg_w: Array[float] = []
	if not scrolls:
		for i in options.size():
			seg_w.append(avail / options.size())
	else:
		seg_w = widths
	var area_w := maxf(avail, total) if scrolls else avail
	var inner: Control = holder
	if scrolls:
		var scroll := CookScroll.new()
		scroll.name = "NotebookFilterScroll"
		scroll.vertical = false
		scroll.size = Vector2(avail, FILTER_H)
		scroll.content.size = Vector2(area_w, FILTER_H)
		holder.add_child(scroll)
		_filter_scroll = scroll
		inner = scroll.content
		# Esmaecimento nas pontas quando há mais segmentos para aquele lado (a cor é a da pista do filtro).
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
			fade.name = "FilterFadeLeft" if side == 0 else "FilterFadeRight"
			fade.texture = texture
			fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			fade.stretch_mode = TextureRect.STRETCH_SCALE
			fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fade.size = Vector2(22, FILTER_H - 8.0)
			fade.position = Vector2(0.0 if side == 0 else avail - 22.0, 4)
			holder.add_child(fade)
			fades.append(fade)
		_filter_fades = fades
		scroll.scrolled.connect(_sync_filter_fades)
		_sync_filter_fades.call_deferred()
	var x := 0.0
	var selected_rect := Rect2()
	for j in options.size():
		var entry: Dictionary = options[j]
		var id := str(entry.id)
		var on := id == filter
		var rect := Rect2(x, 0, seg_w[j], FILTER_H)
		if on:
			CookV2.box(inner, "filter_on", rect, 50, FILTER_H / 96.0, "On")
			selected_rect = rect
		x += seg_w[j]
	x = 0.0
	for j in options.size():
		var entry: Dictionary = options[j]
		var id := str(entry.id)
		var on := id == filter
		var rect := Rect2(x, 0, seg_w[j], FILTER_H)
		_t(inner, str(entry.text), Rect2(rect.position.x + 3.0, 0, rect.size.x - 6.0, FILTER_H), 13, INK if on else SOFT, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, "Text%d" % j)
		if j > 0 and options[j - 1].id != filter and id != filter:
			var line := ColorRect.new()
			line.name = "Line%d" % j
			line.color = CookV2.LINE
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.position = Vector2(rect.position.x - 0.5, 8)
			line.size = Vector2(1, 14)
			inner.add_child(line)
		if bool(entry.get("alert", false)):
			CookV2.contained(inner, "alert", Vector2(rect.end.x - 8.0, 7.0), 14.0, "NewBadge")
		var node := Control.new()
		node.name = "NotebookTab_" + id
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.position = rect.position
		node.size = rect.size
		node.set_meta("selected", on)
		node.set_meta("on_tap", _pick_filter.bind(id))
		inner.add_child(node)
		if not scrolls:
			CookV2.tap_target(node, _pick_filter.bind(id))
		x += seg_w[j]
	if scrolls and selected_rect.has_area():
		_filter_scroll.scroll_to_show(selected_rect, false)


func _sync_filter_fades() -> void:
	if not is_instance_valid(_filter_scroll) or _filter_fades.size() < 2 or not is_instance_valid(_filter_fades[0]) or not is_instance_valid(_filter_fades[1]):
		return
	_filter_fades[0].visible = _filter_scroll.offset > 1.0
	_filter_fades[1].visible = _filter_scroll.offset < _filter_scroll.max_offset() - 1.0


func _pick_filter(id: String) -> void:
	filters[section] = id
	filter = id
	_grid_offset = 0.0
	_rebuild_content()


# --- Conteúdo ------------------------------------------------------------------------------------

## Estilo dos cartões da seção/filtro: colunas, altura e desenho (`small` ícone em cima, `wide` ícone à esquerda, `row` linha cheia).
func _style() -> Dictionary:
	match section:
		"resources":
			return {"kind": "small", "cols": 3, "h": 100.0}
		"stations":
			return {"kind": "wide", "cols": 2, "h": 66.0}
		"growth":
			if filter == "tastes":
				return {"kind": "small", "cols": 3, "h": 100.0}
			return {"kind": "row", "cols": 1, "h": 56.0}
		"collection":
			if filter == "friends":
				return {"kind": "wide", "cols": 2, "h": 66.0}
			if filter == "fish":
				return {"kind": "small", "cols": 3, "h": 106.0}
			return {"kind": "small", "cols": 3, "h": 100.0}
		"tricks":
			return {"kind": "row", "cols": 1, "h": 58.0}
	return {"kind": "small", "cols": 3, "h": 100.0}


func _grid(top: float, bottom: float, view: Dictionary) -> void:
	var g := geo
	var grid_w := g.iw - LANE - 5.0
	var lane := CookLane.new()
	_content.add_child(lane)
	lane.setup(Rect2(g.ix0 - 4.0, top - 4.0, grid_w + 8.0, bottom - top + 4.0), g.ix1 - LANE / 2.0, 80.0, "Notebook")
	lane.name = "NotebookGrid"
	_grid_lane = lane
	var y := LIST_TOP
	var blocks: Array = view.get("blocks", [])
	for block: Dictionary in blocks:
		y = _block(lane.content, block, y, grid_w)
	if blocks.is_empty():
		var message := str(view.get("empty", "Nada por aqui ainda."))
		var empty := _t(lane.content, message, Rect2(4, y + 8.0, grid_w, 40), 13, SOFT, HORIZONTAL_ALIGNMENT_CENTER, 11, 2, "NotebookEmpty")
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		y += 56.0
	lane.finish(y + 4.0)
	lane.scroll.move_to(_grid_offset)
	lane.sync()


## Um bloco: título + contagem (+ ação), linhas de texto e a grade de cartões. Devolve o y seguinte.
func _block(content: Control, block: Dictionary, y: float, grid_w: float) -> float:
	var title := str(block.get("title", ""))
	if title != "":
		var count := str(block.get("count", ""))
		var count_w := CookPanel.text_width(count, 12) + 8.0 if count != "" else 0.0
		var action: Variant = block.get("action")
		var action_w := 0.0
		if action is Control:
			action_w = 76.0
		_t(content, title, Rect2(4, y, grid_w - count_w - action_w - 4.0, TITLE_H), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, 11, 1, "BlockTitle")
		if count != "":
			_t(content, count, Rect2(grid_w + 4.0 - count_w - action_w, y, count_w, TITLE_H), 12, SOFT, HORIZONTAL_ALIGNMENT_RIGHT, 11, 1, "BlockCount")
		if action is Control:
			var control := action as Control
			var action_name := str(control.name)
			if action_name.begins_with("ClaimFind_"):
				var set_id := action_name.trim_prefix("ClaimFind_")
				CookV2.small_button(content, action_name, "Pegar", Rect2(grid_w + 4.0 - 72.0, y - 2.0, 72.0, 28.0), func() -> void:
					var reason := GameState.claim_find_set(set_id)
					if reason != "":
						Events.toast_requested.emit(reason), false, true)
			else:
				CookV2.contained(content, "check", Vector2(grid_w - 10.0, y + 12.0), 20.0, action_name)
			control.free()
		y += TITLE_H + 2.0
	for line: String in block.get("lines", []):
		var lines := CookV2.line_count(line, grid_w - 12.0, 12)
		if section == "growth" and filter == "diary":
			var card_h := 14.0 * lines + 16.0
			var card := _plain("DiaryLine", Vector2(4, y), Vector2(grid_w, card_h))
			content.add_child(card)
			CookV2.box(card, "card", Rect2(0, 0, grid_w, card_h), 40, 0.30, "Art")
			_t(card, line, Rect2(10, 8, grid_w - 20.0, 14.0 * lines), 12, INK, HORIZONTAL_ALIGNMENT_LEFT, 11, lines, "DiaryText").vertical_alignment = VERTICAL_ALIGNMENT_TOP
			y += card_h + CARD_GAP
		else:
			var label := _t(content, line, Rect2(4, y, grid_w - 8.0, 14.0 * lines), 12, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 11, lines, "NotebookLine")
			label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			y += 14.0 * lines + 6.0
	var tiles: Array = block.get("tiles", [])
	if not tiles.is_empty():
		var style := _style()
		var cols := int(style.cols)
		var card_w := (grid_w - CARD_GAP * (cols - 1)) / cols
		var card_h := float(style.h)
		for i in tiles.size():
			var card := _card(tiles[i] as Dictionary, str(style.kind), card_w, card_h)
			card.position = Vector2(4.0 + (i % cols) * (card_w + CARD_GAP), y + (i / cols) * (card_h + CARD_GAP))
			content.add_child(card)
		y += int(ceil(float(tiles.size()) / cols)) * (card_h + CARD_GAP)
	return y + 4.0


## Cartão do conteúdo (mesma peça `card` do livro): ícone + nome (+ linha secundária, quantidade, marcas).
func _card(tile: Dictionary, kind: String, width: float, height: float) -> Control:
	var dim := bool(tile.get("dim", false))
	var wearing := str(tile.get("mark", "")) == "check" and str(tile.get("name", "")).begins_with("Equip_")
	var card := _plain(str(tile.get("name", "Card")), Vector2.ZERO, Vector2(width, height))
	card.set_meta("dim", dim)
	CookV2.box(card, "card_on" if wearing else "card", Rect2(0, 0, width, height), 40, 0.30, "Art")
	var caption := str(tile.get("caption", ""))
	if tile.has("record"):
		caption = caption.get_slice("\n", 0)
	match kind:
		"wide":
			_icon_pic(card, tile.get("icon") as Texture2D, Vector2(25, height / 2.0), 38.0, dim, "Picture")
			var sub := str(tile.get("sub", ""))
			var name_rect := Rect2(46, 5, width - 50.0, height - 10.0 if sub == "" else 36.0)
			var px := 14
			var label := _t(card, caption, name_rect, px, INK if not dim else SOFT, HORIZONTAL_ALIGNMENT_LEFT, 10, 2, "Caption")
			if sub != "":
				label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
				# Linha secundária "Mundo · Lugar": se não cabe numa linha a 11 px, fica só o lugar (nunca cortada).
				if CookPanel.text_width(sub, 12) > width - 50.0 and " · " in sub:
					sub = sub.get_slice(" · ", 1)
				_t(card, sub, Rect2(46, 43, width - 50.0, 18), 12, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 12, 1, "Sub")
		"row":
			_icon_pic(card, tile.get("icon") as Texture2D, Vector2(28, height / 2.0), 38.0, dim, "Picture")
			var need := int(tile.get("dots_need", 0))
			var right := width - 14.0
			var mark := str(tile.get("mark", ""))
			if mark == "check":
				CookV2.contained(card, "check", Vector2(width - 20.0, height / 2.0), 22.0, "EquippedCheck")
				right = width - 38.0
			elif str(tile.get("count", "")) != "":
				var count := str(tile.get("count", ""))
				var count_w := CookPanel.text_width(count, 13) + 6.0
				_t(card, count, Rect2(width - 12.0 - count_w, 0, count_w, height), 13, SOFT, HORIZONTAL_ALIGNMENT_RIGHT, 11, 1, "Quantity")
				right = width - 18.0 - count_w
			if need > 0:
				_t(card, caption, Rect2(56, 7, right - 56.0, 20), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, 11, 1, "Caption")
				_dots(card, Vector2(56, 36), need, int(tile.get("dots_have", 0)))
				var total := int(tile.get("need", need))
				if total > need:
					_t(card, "%d/%d" % [int(tile.get("have", 0)), total], Rect2(56 + need * 14.0 + 4.0, 28, 60, 18), 12, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 9, 1, "DotsCount")
			else:
				var text_w := right - 56.0 - (86.0 if str(tile.get("name", "")).begins_with("Trick_") else 0.0)
				var row_sub := str(tile.get("sub", ""))
				if row_sub != "":
					_t(card, caption, Rect2(56, 6, text_w, 22), 14, INK if not dim else SOFT, HORIZONTAL_ALIGNMENT_LEFT, 11, 1, "Caption")
					_t(card, row_sub, Rect2(56, 30, text_w, 20), 12, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 10, 1, "Sub")
				else:
					_t(card, caption, Rect2(56, 0, text_w, height), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, 11, 2, "Caption")
				if str(tile.get("name", "")).begins_with("Trick_"):
					var reason := str(tile.get("tooltip", ""))
					var tap: Callable = tile.get("on_tap", Callable())
					CookV2.small_button(card, "Do_" + str(tile.name), "Fazer", Rect2(width - 12.0 - 72.0, (height - 32.0) / 2.0, 72.0, 32.0), tap, reason != "", true)
		_:
			_icon_pic(card, tile.get("icon") as Texture2D, Vector2(width / 2.0, 6.0 + 19.0), 38.0, dim, "Picture")
			var name_top := 47.0
			var bottom_pad := 4.0
			var record := str(tile.get("record", ""))
			var name_h := height - name_top - bottom_pad - (17.0 if record != "" else 0.0)
			var label := _t(card, caption, Rect2(3, name_top, width - 6.0, name_h), 12, INK if not dim else SOFT, HORIZONTAL_ALIGNMENT_CENTER, 12, clampi(int(name_h / 15.0), 1, 3), "Caption")
			label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			if record != "":
				_t(card, record, Rect2(3, height - 21.0, width - 6.0, 17.0), 12, SOFT, HORIZONTAL_ALIGNMENT_CENTER, 9, 1, "Record")
			var count := str(tile.get("count", ""))
			if count != "":
				var pill_w := CookPanel.text_width(count, 12) + 12.0
				CookV2.box(card, "pill_neutral", Rect2(width - pill_w - 4.0, 4.0, pill_w, 18.0), 38, 18.0 / 77.0, "QuantityPill")
				_t(card, count, Rect2(width - pill_w - 4.0, 4.0, pill_w, 18.0), 12, INK, HORIZONTAL_ALIGNMENT_CENTER, 9, 1, "Quantity")
	_marks(card, tile, kind, width, height)
	if bool(tile.get("badge", false)):
		CookV2.contained(card, "alert", Vector2(width - 8.0, 8.0), 14.0, "NewBadge")
	card.set_meta("on_tap", _tile_tap.bind(tile))
	return card


## Marcas do canto: ✓ vestido, cadeado, estrela de Gigante, carinha/coração do Paladar.
func _marks(card: Control, tile: Dictionary, kind: String, width: float, _height: float) -> void:
	var mark := str(tile.get("mark", ""))
	if mark == "check" and kind != "row":
		CookV2.contained(card, "check", Vector2(width - 16.0, 16.0), 20.0, "EquippedCheck")
	elif mark == "lock":
		var lock := CookV2.file_texture(HomeUi.DIR + "farm_lock.png")
		CookV2.picture(card, lock, Vector2(width - 15.0, 16.0), Vector2(18, 18.0 * lock.get_height() / lock.get_width()), "ClothingLock")
	elif mark == "star":
		var star := TextureRect.new()
		star.name = "GiantStar"
		star.texture = UiKit.ui_icon("rare_star")
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star.size = Vector2(22, 22)
		star.position = Vector2(4, 4)
		card.add_child(star)
	elif mark == "heart" or mark.begins_with("face_"):
		var face := CodexUi._taste_face(mark.trim_prefix("face_"))
		face.position = Vector2(width - face.size.x - 4.0, 4.0)
		card.add_child(face)


## Ícone no quadrado `box_px` centrado: pixel em escala inteira e nítido (nunca maior que o quadrado), ilustração suave.
func _icon_pic(parent: Control, texture: Texture2D, center: Vector2, box_px: float, dim: bool, node_name: String) -> Control:
	if texture == null:
		return null
	var pic := TextureRect.new()
	pic.name = node_name
	pic.texture = texture
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var native := Vector2(texture.get_width(), texture.get_height())
	if native.x <= 32.0 and native.y <= 32.0:
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var factor := maxf(1.0, floorf(box_px / maxf(native.x, native.y)))
		pic.size = native * factor
	else:
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pic.size = native * (box_px / maxf(native.x, native.y))
	pic.position = center - pic.size / 2.0
	if dim:
		pic.modulate = Color(1, 1, 1, 0.45)
	parent.add_child(pic)
	return pic


## Bolinhas de momentos (mel = já tem, vazia = falta).
func _dots(parent: Control, pos: Vector2, need: int, have: int) -> void:
	var dots := Control.new()
	dots.name = "Dots"
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots.position = pos
	dots.size = Vector2(need * 14.0, 12.0)
	dots.draw.connect(func() -> void:
		for i in need:
			var at := Vector2(6.0 + i * 14.0, 6.0)
			dots.draw_circle(at, 5.0, Palette.HONEY if i < have else Palette.SUNKEN, true, -1.0, true)
			dots.draw_arc(at, 5.0, 0.0, TAU, 20, INK, 1.0, true))
	parent.add_child(dots)


func _tile_tap(tile: Dictionary) -> void:
	if tile.has("item"):
		_open_detail("item", str(tile.item))
	elif tile.has("detail"):
		var pair: Array = tile.detail
		if str(pair[0]) == "pillar" and str(pair[1]) == "body":
			GrowthUi.open()
			return
		_open_detail(str(pair[0]), str(pair[1]))
	else:
		var tap: Callable = tile.get("on_tap", Callable())
		if tap.is_valid():
			tap.call()


## Corpo pronto (Missões, Tutoriais) numa rolagem comum que ocupa o resto da altura.
func _body_area(top: float, bottom: float, body: Control, holder_name: String) -> void:
	var g := geo
	var width := g.iw
	var holder := VBoxContainer.new()
	holder.name = holder_name
	holder.custom_minimum_size.x = width - 12.0
	holder.mouse_filter = Control.MOUSE_FILTER_PASS
	holder.add_child(body)
	var area := SellUi.scrolled(holder, width, bottom - top, true, _body_model, "NotebookScroll", "NotebookBar", 8.0)
	area.position = Vector2(g.ix0, top)
	area.custom_minimum_size = Vector2(width, bottom - top)
	area.size = Vector2(width, bottom - top)
	_content.add_child(area)


# --- Detalhe -------------------------------------------------------------------------------------

## Véu escurecido + tábua `cv_plank` do fim da fileira de seções até o fim do creme (como o prato do livro). Sobe dentro do caderninho.
func _sheet(shrink: float = 0.0) -> void:
	var g := geo
	var dim := ColorRect.new()
	dim.name = "NotebookDim"
	dim.color = Color8(60, 30, 10, 90)
	dim.position = Vector2(0, g.fy)
	dim.size = Vector2(g.w, g.cream_bot + 3.0 - g.fy)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.on_tap(dim, close_detail)
	_content.add_child(dim)
	var top_y := _tabs_y + CookV2.Geo.DISC + 20.0 - 4.0 if mode == "notebook" else g.cream_top + 6.0
	var plank := Rect2(g.ix0 - 3.0, top_y + shrink, g.iw + 6.0, g.cream_bot - 4.0 - top_y - shrink)
	var sheet := _plain("NotebookDetail", plank.position, plank.size)
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_content.add_child(sheet)
	CookV2.box(sheet, "plank", Rect2(Vector2.ZERO, plank.size), 48, CookV2.Geo.PLANK_K, "Panel")
	var x0 := CookV2.Geo.P_IN
	var x1 := plank.size.x - CookV2.Geo.P_IN
	var top := CookV2.Geo.P_IN
	var bottom := plank.size.y - CookV2.Geo.P_IN
	_detail_sheet(sheet, DetailModels.build(detail_kind, detail_id), x0, x1, top, bottom)
	var close_rect := Rect2(x1 - 28.0, top + 1.0, 28.0, 28.0)
	var close_node := CookV2.button(sheet, "NotebookDetailClose", close_rect, close_detail)
	CookV2.contained(close_node, "close", close_rect.size / 2.0, 28.0, "Art")
	# A tábua só sobe até onde o conteúdo pede; sobrou espaço → refaz mais baixa.
	if shrink == 0.0 and _detail_slack > 1.0:
		var slack := _detail_slack
		_content.remove_child(dim)
		dim.queue_free()
		_content.remove_child(sheet)
		sheet.queue_free()
		_sheet(floorf(slack))


func _detail_sheet(sheet: Control, model: Dictionary, x0: float, x1: float, top: float, bottom: float) -> void:
	if model.is_empty():
		_t(sheet, "Não encontrado.", Rect2(x0, top, x1 - x0 - 34.0, 22), 14, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 11, 1, "DetailTitle")
		_detail_slack = 0.0
		return
	# Cabeçalho fixo: ícone na caixa de ingrediente, nome (até 3 linhas) e a linha de baixo.
	var frame := CookV2.box(sheet, "ingredient", Rect2(x0, top, 48, 48), 30, 0.2, "DetailFrame")
	frame.set_meta("kind", "picture")
	var icon_center := Vector2(x0 + 24.0, top + 24.0)
	if model.has("item"):
		CookV2.item(sheet, str(model.item), icon_center, 34.0, "DetailIcon")
	else:
		_icon_pic(sheet, model.get("icon") as Texture2D, icon_center, 34.0, false, "DetailIcon")
	var name_left := x0 + 56.0
	var name_w := x1 - 34.0 - name_left
	var title := str(model.title)
	var two := CookV2.line_count(title, name_w, 14) <= 2
	var name_h := 34.0 if two else 52.0
	var has_sub := str(model.get("sub", "")) != ""
	var head_w := name_w
	var title_label := _t(sheet, title, Rect2(name_left, top, head_w, name_h if has_sub else (48.0 if two else 52.0)), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, 12, 2 if two else 3, "DetailTitle")
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP if has_sub else VERTICAL_ALIGNMENT_CENTER
	var head_h := 48.0
	if has_sub:
		var sub := str(model.sub)
		var sub_lines := mini(2, CookV2.line_count(sub, name_w, 12))
		_t(sheet, sub, Rect2(name_left, top + name_h + 1.0, name_w, 15.0 * sub_lines), 12, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 12, sub_lines, "DetailSub")
		head_h = maxf(48.0, name_h + 2.0 + 15.0 * sub_lines)
	# Botões fixos embaixo (até dois: o verde e o amarelo).
	var buttons: Array = model.get("buttons", [])
	var button_y := bottom
	if not buttons.is_empty():
		button_y = bottom - CookV2.Geo.BTN_H
		_detail_buttons(sheet, x0, x1, button_y, buttons)
	var lane_bottom := button_y - (6.0 if not buttons.is_empty() else 0.0)
	var lane := CookLane.new()
	var grid_w := (x1 - x0) - LANE - 5.0
	sheet.add_child(lane)
	lane.setup(Rect2(x0 - 4.0, top + head_h + 6.0, grid_w + 8.0, lane_bottom - (top + head_h + 6.0)), x1 - LANE / 2.0, 60.0, "Detail")
	_sheet_lane = lane
	var y := _detail_body(lane.content, model, 4.0, grid_w)
	lane.finish(y + 4.0)
	_detail_slack = maxf(0.0, lane.area_rect.size.y - (y + 4.0))
	lane.scroll.move_to(_sheet_offset)
	lane.sync()


## Os botões do detalhe: um (verde, largura toda) ou dois (verde e amarelo). Trancado = peça apagada (o toque diz o motivo).
func _detail_buttons(sheet: Control, x0: float, x1: float, y: float, buttons: Array) -> void:
	if buttons.size() >= 2:
		var left: Dictionary = (buttons[0] as Dictionary).duplicate()
		var right: Dictionary = (buttons[1] as Dictionary).duplicate()
		CookV2.two_buttons(sheet, x0, x1, y, left, right)
		return
	var data: Dictionary = buttons[0]
	var width := x1 - x0
	var locked := bool(data.get("locked", false))
	var node := Control.new()
	node.name = str(data.name)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.position = Vector2(x0, y)
	node.size = Vector2(width, CookV2.Geo.BTN_H)
	node.set_meta("locked", locked)
	sheet.add_child(node)
	var rect := Rect2(Vector2.ZERO, node.size)
	if locked:
		CookV2.box(node, "button_locked", rect, 70, CookV2.Geo.BTN_H / 141.0, "Art")
	else:
		CookV2.box(node, "button_green", rect, 57, CookV2.Geo.BTN_H / 111.0, "Art")
	var color := CookV2.INK_SOFT if locked else CookV2.WHITE
	var outline := CookV2.GREEN_OUTLINE if not locked else Color(0, 0, 0, 0)
	CookV2.txt(node, str(data.text), Rect2(12, 0, width - 24.0, CookV2.Geo.BTN_H), 14, color, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, outline, 2 if outline.a > 0.0 else 0, "Text")
	CookV2.tap_target(node, data.action as Callable)


## Corpo rolável do detalhe: chips, bolinhas, régua, destino, avisos e seções de cartõezinhos. Devolve o y seguinte.
func _detail_body(content: Control, model: Dictionary, x: float, width: float) -> float:
	var y := 2.0
	var note := str(model.get("note", ""))
	if note != "":
		var lines := CookV2.line_count(note, width - 4.0, 12)
		_t(content, note, Rect2(x, y, width - 4.0, 15.0 * lines), 12, INK, HORIZONTAL_ALIGNMENT_LEFT, 11, lines, "DetailNote").vertical_alignment = VERTICAL_ALIGNMENT_TOP
		y += 15.0 * lines + 6.0
	var chips: Array = model.get("chips", [])
	if not chips.is_empty():
		y = _chips(content, chips, x, y, width, "DetailChips")
	if model.has("dots"):
		var dots: Dictionary = model.dots
		var holder := _plain("DetailDots", Vector2(x, y), Vector2(width, 16))
		content.add_child(holder)
		_dots(holder, Vector2(0, 2), int(dots.need), int(dots.have))
		_t(holder, "%d/%d" % [int(dots.have), int(dots.need)], Rect2(int(dots.need) * 14.0 + 6.0, 0, 70, 18), 12, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 9, 1, "DotsCount")
		y += 22.0
	if model.has("ruler"):
		y = _ruler(content, model.ruler as Dictionary, x, y, width)
	if model.has("dest"):
		var dest: Dictionary = model.dest
		var row := _plain("DetailDest", Vector2(x, y), Vector2(width, 40))
		content.add_child(row)
		var dest_icon: Texture2D = dest.get("icon")
		if dest_icon != null:
			_icon_pic(row, dest_icon, Vector2(20, 20), 32.0, false, "DestIcon")
		_t(row, str(dest.text), Rect2(46, 0, width - 50.0, 40), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, 10, 1, "DestText")
		y += 44.0
	var lock := str(model.get("lock", ""))
	if lock != "":
		var lines := CookV2.line_count(lock, width - 28.0, 12)
		var warn := _plain("DetailLock", Vector2(x, y), Vector2(width, 15.0 * lines + 4.0))
		content.add_child(warn)
		CookV2.contained(warn, "alert", Vector2(8, 9), 14.0, "LockIcon")
		_t(warn, lock, Rect2(24, 2, width - 28.0, 15.0 * lines), 12, WARN, HORIZONTAL_ALIGNMENT_LEFT, 12, lines, "LockText").vertical_alignment = VERTICAL_ALIGNMENT_TOP
		y += 15.0 * lines + 10.0
	var section_index := 0
	for part: Dictionary in model.get("sections", []):
		var links: Array = part.links
		if links.is_empty():
			continue
		_t(content, str(part.title), Rect2(x, y, width, 20), 14, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 10, 1, "DetailSection")
		y += 22.0
		var cols := 3
		var link_w := (width - 4.0 - CARD_GAP * (cols - 1)) / cols
		var link_h := 80.0
		for i in links.size():
			var link := _link_card(links[i] as Dictionary, link_w, link_h, section_index * 100 + i)
			link.position = Vector2(x + (i % cols) * (link_w + CARD_GAP), y + (i / cols) * (link_h + CARD_GAP))
			content.add_child(link)
		y += int(ceil(float(links.size()) / cols)) * (link_h + CARD_GAP)
		section_index += 1
	var more: Variant = model.get("more")
	if more is Dictionary:
		var more_data: Dictionary = more
		CookV2.small_button(content, "DetailMore", str(more_data.text), Rect2(x, y, 130.0, 32.0), more_data.action as Callable, false, true)
		y += 38.0
	return y


## Cartõezinho de origem/uso: ícone em cima e o nome (até 2 linhas); apagado se o mundo ainda está fechado.
func _link_card(link: Dictionary, width: float, height: float, index: int) -> Control:
	var card := _plain("DetailLink_%d" % index, Vector2.ZERO, Vector2(width, height))
	var closed := false
	var target: Dictionary = link.get("target", {})
	if target.has("world") and Places.world_error(str(target.world)) != "":
		closed = true
	CookV2.box(card, "card", Rect2(0, 0, width, height), 40, 0.30, "Art")
	_icon_pic(card, link.get("icon") as Texture2D, Vector2(width / 2.0, 23.0), 32.0, closed, "Picture")
	var label := _t(card, str(link.name), Rect2(3, 43, width - 6.0, height - 47.0), 12, INK if not closed else SOFT, HORIZONTAL_ALIGNMENT_CENTER, 12, 2, "Caption")
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if link.has("item"):
		card.set_meta("on_tap", _open_detail.bind("item", str(link.item)))
	elif not target.is_empty():
		card.set_meta("on_tap", Places.go.bind(target))
	return card


## Chips em linhas que quebram sozinhas (pílulas `cv_pill_*`). Com ícone a pílula tem 36 px e o ícone pixel de 32 px fica inteiro, à
## esquerda, a 6 px do texto e dentro da borda. Devolve o y seguinte.
func _chips(content: Control, chips: Array, x: float, y: float, width: float, node_name: String) -> float:
	var holder := _plain(node_name, Vector2(x, y), Vector2(width, 22))
	content.add_child(holder)
	var cx := 0.0
	var cy := 0.0
	var row_h := 0.0
	for data: Dictionary in chips:
		var text := str(data.text)
		var icon: Texture2D = data.get("icon")
		var chip_h := 40.0 if icon != null else 26.0
		var icon_w := 0.0
		if icon != null:
			icon_w = float(icon.get_width()) if icon.get_width() <= 32 else 32.0
		var left := (6.0 + icon_w + 6.0) if icon != null else 10.0
		var chip_w := minf(width, left + CookPanel.text_width(text, 12) + 12.0)
		if cx > 0.0 and cx + chip_w > width:
			cx = 0.0
			cy += row_h + 4.0
			row_h = 0.0
		row_h = maxf(row_h, chip_h)
		var tone := str(data.get("tone", ""))
		var piece := {"have": "pill_ok", "missing": "pill_missing", "gold": "pill_gold"}.get(tone, "pill_neutral") as String
		var chip := _plain(str(data.get("name", "Chip")), Vector2(cx, cy), Vector2(chip_w, chip_h))
		holder.add_child(chip)
		CookV2.box(chip, piece, Rect2(0, 0, chip_w, chip_h), 38, chip_h / 77.0, "Art")
		if icon != null:
			_icon_pic(chip, icon, Vector2(6.0 + icon_w / 2.0, chip_h / 2.0), 32.0, false, "Icon")
		var color := CookV2.WHITE if tone in ["have", "missing"] else INK
		_t(chip, text, Rect2(left, 0, chip_w - left - 8.0, chip_h), 12, color, HORIZONTAL_ALIGNMENT_LEFT, 10, 1, "Text")
		var tap: Callable = data.get("tap", Callable())
		if tap.is_valid():
			chip.set_meta("on_tap", tap)
		cx += chip_w + 6.0
	holder.size.y = cy + row_h
	return y + cy + row_h + 8.0


## Régua com a faixa real do peixe (min–max cm) e a marca do recorde.
func _ruler(content: Control, data: Dictionary, x: float, y: float, width: float) -> float:
	var low := float(data.low)
	var high := float(data.high)
	var best := float(data.best)
	var ruler := Control.new()
	ruler.name = "FishRuler"
	ruler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ruler.position = Vector2(x, y)
	ruler.size = Vector2(width, 44)
	ruler.draw.connect(func() -> void:
		var w := ruler.size.x
		var line_y := 22.0
		ruler.draw_rect(Rect2(8, line_y, w - 16, 10), Palette.WOOD_INSET, true)
		ruler.draw_rect(Rect2(8, line_y, w - 16, 10), Palette.WOOD_INK, false, 1.5)
		for i in 11:
			var tick_x := 8.0 + (w - 16.0) * float(i) / 10.0
			ruler.draw_line(Vector2(tick_x, line_y), Vector2(tick_x, line_y + (10.0 if i % 5 == 0 else 5.0)), Palette.WOOD_INK, 1.0)
		var font := ThemeDB.fallback_font
		ruler.draw_string(font, Vector2(8, 15), CodexSections.fish_cm(low).replace(",0", ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.WOOD_INK)
		ruler.draw_string(font, Vector2(0, 15), CodexSections.fish_cm(high).replace(",0", ""), HORIZONTAL_ALIGNMENT_RIGHT, w - 8.0, 12, Palette.WOOD_INK)
		if best > 0.0:
			var fraction := clampf((best - low) / maxf(0.1, high - low), 0.0, 1.0)
			var mark_x := 8.0 + (w - 16.0) * fraction
			var shape := PackedVector2Array([Vector2(mark_x - 6, line_y + 22), Vector2(mark_x + 6, line_y + 22), Vector2(mark_x, line_y + 10), Vector2(mark_x - 6, line_y + 22)])
			ruler.draw_colored_polygon(shape, Palette.HONEY)
			ruler.draw_polyline(shape, Palette.WOOD_INK, 1.5))
	content.add_child(ruler)
	return y + 48.0


# --- Modelos do detalhe ---------------------------------------------------------------------------

## Monta o que cada detalhe mostra (só lê o estado): `{title, sub, icon|item, note, chips, dots, ruler, dest, lock, sections,
## buttons, more}`. Cada botão: `{name, text, action, locked}`.
class DetailModels:
	static func build(kind: String, id: String) -> Dictionary:
		match kind:
			"item":
				return _item(id)
			"station":
				return _station(id)
			"crop":
				return _crop(id)
			"route":
				return _route(id)
			"pillar":
				return _pillar(id)
			"fish":
				return _fish(id)
		return {}


	static func _named(links: Array[Dictionary]) -> Array:
		var result: Array = []
		for link in links:
			if str(link.get("name", "")) != "":
				result.append(link)
		return result


	static func _item_chip(id: String, qty: int = 1) -> Dictionary:
		return {"icon": Database.item_icon(id), "text": ("%d× " % qty if qty > 1 else "") + Database.item_name(id), "tap": NotebookPanel._tap_item.bind(id), "name": "Chip_" + id}


	static func _item(id: String) -> Dictionary:
		var item: Dictionary = Database.items.get(id, {})
		if item.is_empty():
			return {}
		var amount := GameState.inventory.count(id)
		var model := {"item": id, "title": Database.item_name(id), "sub": "Quantidade: %d" % amount if amount > 0 else "Você não tem", "note": str(item.get("note", ""))}
		var chips: Array = []
		var price := int(item.get("sell_price", 0))
		if price > 0:
			chips.append({"icon": UiKit.ui_icon("coin"), "text": "Vende por %d" % price, "name": "PriceChip"})
		if item.has("feed"):
			for need_id: String in item.feed:
				var gain := int(item.feed[need_id])
				chips.append({"icon": Database.need_icon(need_id), "text": "%+d" % gain, "tone": "have" if gain > 0 else "missing"})
		var depot := GameState.storage_of(id)
		if depot != "" and GameState.storage_active(depot):
			var used := GameState.storage_used(depot)
			var capacity := GameState.storage_capacity(depot)
			var data: Dictionary = Database.progression.storage[depot]
			var building: Dictionary = Database.progression.upgrades.get(str(data.get("building", "")), {})
			chips.append({"icon": UiKit.ui_icon(str(building.get("icon", "station_" + depot))), "text": "%s %d/%d" % [GameState.storage_name(depot), used, capacity], "tone": "missing" if used >= capacity else "", "name": "DepotRow"})
		model["chips"] = chips
		var sections: Array = []
		sections.append({"title": "Origem", "links": _named(SheetBuilder._sources(id))})
		sections.append({"title": "Usado em", "links": _named(SheetBuilder._uses(id))})
		model["sections"] = sections
		var price_value := int(item.get("sell_price", 0))
		var actions := ItemUi._actions(id, item, amount, price_value)
		var list: Array = actions.list
		var buttons: Array = []
		for i in mini(2, list.size()):
			var entry: Dictionary = list[i]
			buttons.append({"name": str(entry.name), "text": str(entry.text), "action": entry.fn})
		model["buttons"] = buttons
		if list.size() > 2:
			model["more"] = {"text": "Ver item completo", "action": CodexSections.open_item.bind(id)}
		model["lock"] = str(actions.lock)
		return model


	## Destino da estação/planta/rota: texto "Casa › Cozinha", erro de mundo/lugar e o destino (com "Compre" se falta comprar).
	static func _dest(target: Dictionary, station_id: String = "") -> Dictionary:
		if target.is_empty():
			return {}
		var upgrade := Database.station_upgrade(station_id)
		var world: Dictionary = Database.worlds[target.world]
		var spot := str(target.get("spot", target.place))
		var place: Dictionary = world.places[spot]
		var error := Places.world_error(str(target.world))
		if error == "":
			error = Places.place_error(place)
		var needs_buy: bool = upgrade != "" and Database.progression.upgrades.has(upgrade) and not GameState.has_upgrade(upgrade)
		var destination := Places.goal_target({"type": "owned", "key": upgrade}) if needs_buy else target
		return {"text": "%s › %s" % [world.name, place.name], "icon": UiKit.ui_icon(str(world.get("icon", ""))), "error": error, "destination": destination,
			"buy": ("Compre: " + str(Database.stations[station_id].name)) if needs_buy else "", "suffix": "%s_%s" % [target.world, spot]}


	static func _go_buttons(model: Dictionary, dest: Dictionary, label: String = "Ir", name_prefix: String = "ManualGo_") -> void:
		if dest.is_empty():
			return
		model["dest"] = {"text": str(dest.text), "icon": dest.icon}
		var chips: Array = model.get("chips", [])
		if str(dest.buy) != "":
			chips.append({"icon": UiKit.ui_icon("coin"), "text": str(dest.buy), "tone": "gold", "name": "BuyChip"})
			model["chips"] = chips
		if str(dest.error) != "":
			model["buttons"] = [{"name": "Locked_" + name_prefix + str(dest.suffix), "text": "Ir", "locked": true, "action": func() -> void:
				Events.toast_requested.emit(str(dest.error))}]
			return
		model["buttons"] = [{"name": name_prefix + str(dest.suffix), "text": label, "action": Places.go.bind(dest.destination)}]


	static func _station(id: String) -> Dictionary:
		var data: Dictionary = Database.stations[id]
		var model := {"icon": CodexSections._station_icon(id), "title": str(data.name)}
		var links: Array = []
		var seen := {}
		for recipe_id: String in Database.recipes_for(id):
			var out := Database.recipe_output(Database.recipes[recipe_id])
			if not seen.has(out):
				seen[out] = true
				links.append({"icon": CodexSections.item_icon(out), "name": Database.item_name(out), "item": out})
		model["sections"] = [{"title": "Faz", "links": links}]
		_go_buttons(model, _dest(GameManual.focused("station:" + id), id))
		return model


	static func _crop(id: String) -> Dictionary:
		var crop: Dictionary = Database.crops[id]
		var out := CodexSections._first_key(crop.get("yield", {}))
		var model := {"icon": CodexSections.item_icon(out), "title": Database.item_name(out)}
		var chips: Array = [{"icon": UiKit.ctl_icon("clock"), "text": TimeText.short(int(crop.seconds))}]
		for item_id: String in crop.get("yield", {}):
			chips.append(_item_chip(item_id, int(crop.yield[item_id])))
		model["chips"] = chips
		model["lock"] = GameState.requirement_error(crop.get("requirements", {}))
		_go_buttons(model, _dest(GameManual.focused("farm", "crop:" + id)))
		return model


	static func _route(id: String) -> Dictionary:
		var route: Dictionary = Database.progression.activities[id]
		var model := {"icon": UiKit.ui_icon(str(route.get("icon", ""))), "title": str(route.name)}
		var chips: Array = [{"icon": UiKit.ctl_icon("clock"), "text": TimeText.short(int(route.seconds))}]
		var items: Dictionary = route.rewards.get("items", {})
		for item_id: String in items:
			chips.append(_item_chip(item_id, int(items[item_id])))
		model["chips"] = chips
		model["lock"] = GameState.requirement_error(route.get("requirements", {}))
		_go_buttons(model, _dest(GameManual.focused("routes:" + str(route.place), "route:" + id)))
		return model


	static func _pillar(id: String) -> Dictionary:
		var pillar: Dictionary = Database.growth.pillars[id]
		var model := {"icon": UiKit.ui_icon(str(pillar.icon)), "title": str(pillar.name)}
		var have := int(GameState.growth.phase_moments.get(id, 0))
		var need := GameState.growth.phase_need(id)
		if need > 0:
			model["dots"] = {"have": mini(have, need), "need": mini(need, 12)}
		var chips: Array = []
		for source: String in Database.growth.moments.sources:
			var rule: Dictionary = Database.growth.moments.sources[source]
			if str(rule.pillar) != id or not rule.has("label"):
				continue
			var entry := {"icon": UiKit.ui_icon(str(pillar.icon)), "text": str(rule.label), "name": "Origin_" + source}
			if rule.has("go"):
				entry["tap"] = Places.go.bind(WishUi.go_target({"go": rule.go}))
			chips.append(entry)
		model["chips"] = chips
		return model


	static func _fish(id: String) -> Dictionary:
		var def: Dictionary = Database.fishing.fish[id]
		var record: Dictionary = GameState.fishing.record(id)
		var got := not record.is_empty()
		var model := {"icon": CodexSections.item_icon(id), "title": Database.item_name(id) if got else "Peixe da lagoa"}
		if got:
			model["sub"] = CodexSections._fish_motion_line(str(def.motion))
		model["ruler"] = {"low": float(def.cm[0]), "high": float(def.cm[1]), "best": float(record.get("best_cm", 0.0))}
		var chips: Array = []
		if got:
			chips.append({"icon": UiKit.ui_icon("rare_star"), "text": "Recorde " + CodexSections.fish_cm(float(record.best_cm)), "name": "FishRecord"})
			chips.append({"icon": CodexSections.item_icon(id), "text": "Pegou %d" % int(record.count), "name": "FishCount"})
			chips.append({"icon": UiKit.ui_icon("rare_star"), "text": "Gigantes %d" % int(record.gigantes), "name": "FishGiants"})
			chips.append({"icon": UiKit.ui_icon("item_fish_tilapia"), "text": "Perfeitas %d" % int(record.perfects), "name": "FishPerfects"})
		else:
			chips.append({"icon": UiKit.ctl_icon("clock"), "text": "Ainda não pegou", "name": "FishNever"})
		var rod_id := CodexSections.fish_rod(id)
		var bait := str(def.bait)
		chips.append({"icon": Database.item_icon(bait), "text": Database.item_name(bait), "tap": NotebookPanel._tap_item.bind(bait), "name": "FishBait"})
		chips.append({"icon": load(str(Database.fishing.rods[rod_id].icon)) as Texture2D, "text": str(Database.fishing.rods[rod_id].name), "name": "FishRod"})
		model["chips"] = chips
		var error := Places.world_error("farm")
		if error == "" and GameState.current_rod() == "":
			error = "Você ainda não tem uma vara"
		if error != "":
			model["buttons"] = [{"name": "Locked_FishGo", "text": "Ir pescar", "locked": true, "action": func() -> void:
				Events.toast_requested.emit(error)}]
		else:
			model["buttons"] = [{"name": "FishGo", "text": "Ir pescar", "action": Places.go.bind({"world": "farm", "place": "fishing"})}]
		return model


## Toque num item de chip/cartão: abre o detalhe dele aqui mesmo (se o caderninho está aberto).
static func _tap_item(id: String) -> void:
	var panel := current()
	if panel != null:
		panel._open_detail("item", id)
