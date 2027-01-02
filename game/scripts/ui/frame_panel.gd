class_name FramePanel
extends Control
## Casca única das telas de consulta (Crescimento, Hoje): a moldura do fogão v2 (a mesma do Livro de receitas)
## no lugar da folha de madeira `Sheet`. Control filho da casca (`Main`), z 4 absoluto (abaixo do HUD e das abas), placa com o
## título em cima, X redondo, miolo creme entre o HUD e a tábua de abas e a linha 2 do HUD escondida enquanto aberto.
## Toque fora, X, Esc, abrir outra folha/tela, viajar ou trocar de aba fecham.
##
## `FramePanel.open({name, title, content, left, right})`: `content` é o corpo pronto (um `LiveBox`, que se refaz sozinho) e vai numa
## rolagem por dentro (`FrameScroll`/`FrameBar`); `left`/`right` são botões redondos de madeira (44 px de toque) que ficam ao lado da
## placa, o da direita colado ao X. Nenhuma regra mora aqui.
##
## `FramePanel.open({name, page})` abre uma página inteira no lugar da moldura (Crescimento, Dia e noite): `page` é um Control que
## cobre a tela toda, com o HUD escondido e as abas por cima, e recebe `place(tamanho, base)` (base = onde começam as abas).

const TAP := 44.0

static var _current: FramePanel

var geo: CookV2.Geo
var closing := false
var scroll_model: Dictionary = {"scroll": 0}

var _spec: Dictionary = {}
var _host: Control
var _layer: Control
var _catcher: Control
var _blocked_main: Node
var _world_bar: CanvasItem
var _world_bar_was := false
var _layout_key := ""
var _content: Control
var _buttons: Array[Control] = []
var _banner: Control
var _page: Control
var _bar: Control  ## a barra de baixo de toda tela cheia (`ScreenBar`), no modo página
var _tabs: Array = []


## Abre a tela (uma só por vez; fecha o fogão, o livro, o caderninho e qualquer folha). Devolve o painel, ou null sem a casca.
static func open(spec: Dictionary) -> FramePanel:
	var tree := Engine.get_main_loop() as SceneTree
	var host := tree.root.find_child("Main", true, false) as Control
	if host == null:
		return null
	if is_instance_valid(_current):
		_current.close(true)
	CookPanel.close_current(true)
	RecipeBookPanel.close_current(true)
	NotebookScreen.close_current(true)
	ActionTray.close_current(true)
	Events.sheet_close_requested.emit()
	var panel := FramePanel.new()
	panel.name = str(spec.get("name", "FramePanel"))
	panel._spec = spec
	_current = panel
	panel._build(host)
	return panel


static func current() -> FramePanel:
	return _current if is_instance_valid(_current) and not _current.closing else null


## Há uma tela dessas aberta com esse nome de nó (`GrowthScreen`, `TodayScreen`)?
static func is_open_named(node_name: String) -> bool:
	var panel := current()
	return panel != null and panel.name == node_name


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
	for pair: Array in [[Events.sheet_requested, _on_sheet], [Events.sheet_close_requested, _on_sheet_close], [Events.world_requested, _on_world]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])
	if is_instance_valid(_host) and _host.resized.is_connected(_apply_layout):
		_host.resized.disconnect(_apply_layout)
	if is_instance_valid(_blocked_main):
		_blocked_main.call("set_row2_blocker", "frame_panel", false)
		if _page != null:
			_blocked_main.call("set_hud_hidden", "frame_page", false)
			_blocked_main.call("set_tabs_hidden", "frame_page", false)
	if is_instance_valid(_world_bar) and _world_bar_was:
		_world_bar.visible = true
	_world_bar = null
	if is_instance_valid(_catcher):
		_catcher.queue_free()
	if immediate or Motion.reduced or not is_inside_tree():
		if get_parent() != null:
			get_parent().remove_child(self)  # sai da árvore já: o nome fica livre para o próximo painel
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


func _on_sheet(_title: String, _node: Control) -> void:
	close(true)


func _on_sheet_close() -> void:
	close(true)


func _on_world(_world: String, _place: String) -> void:
	close(true)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


func _build(host: Control) -> void:
	_host = host
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 4
	z_as_relative = false
	_page = _spec.get("page") as Control
	if _page == null:
		_catcher = CookV2.make_catcher(host, str(name) + "Catcher", func() -> void: close())
	host.add_child(self)
	_apply_layout()
	host.resized.connect(_apply_layout)
	Events.sheet_requested.connect(_on_sheet)
	Events.sheet_close_requested.connect(_on_sheet_close)
	Events.world_requested.connect(_on_world)
	if host.has_method("set_row2_blocker"):
		_blocked_main = host
		host.call("set_row2_blocker", "frame_panel", true)
		if _page != null:
			host.call("set_hud_hidden", "frame_page", true)
			host.call("set_tabs_hidden", "frame_page", true)
	_world_bar = host.find_child("WorldBar", true, false) as CanvasItem
	if _world_bar != null:
		_world_bar_was = _world_bar.visible
		_world_bar.visible = false
	if not Motion.reduced:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.14)


func _apply_layout() -> void:
	if closing or not is_instance_valid(_host):
		return
	var g := CookV2.shell_geo(_host, bool(_spec.get("banner", false)))
	if g.key == _layout_key:
		return
	_layout_key = g.key
	geo = g
	position = Vector2.ZERO
	size = _host.size
	if _page != null:
		if _page.get_parent() == null:
			add_child(_page)
		_page.position = Vector2.ZERO
		_page.size = size
		var tall := ScreenBar.tall(size.x)
		_page.call("place", size, size.y - tall + 2.0)
		_place_bar(tall)
		return
	if is_instance_valid(_layer):
		remove_child(_layer)
		_layer.queue_free()
	_layer = Control.new()
	_layer.name = "Frame"
	_layer.size = size
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layer)
	CookV2.build_frame(_layer, g, str(_spec.get("title", "")))
	_mount_content(g)
	CookV2.build_close(_layer, g, func() -> void: close())
	_mount_buttons(g)
	if is_instance_valid(_banner):
		_banner.size = Vector2(size.x, CookV2.banner_height(size.y))
		move_child(_banner, 0)


## Banner de cena (fora do miolo creme, de y = 0 até a junção com a moldura, abaixo do HUD e da moldura na ordem de desenho).
## Troca o anterior; o corpo chama isto a cada reconstrução.
func set_banner(stage: Control) -> void:
	if is_instance_valid(_banner) and _banner != stage:
		remove_child(_banner)
		_banner.queue_free()
	_banner = stage
	if stage.get_parent() != null and stage.get_parent() != self:
		stage.get_parent().remove_child(stage)
	if stage.get_parent() != self:
		add_child(stage)
	stage.position = Vector2.ZERO
	move_child(stage, 0)


## O corpo pronto numa rolagem do tamanho do miolo creme (a barra fina só aparece se passar).
func _mount_content(g: CookV2.Geo) -> void:
	var body := _spec.get("content") as Control
	if body == null:
		return
	if body.get_parent() != null:
		body.get_parent().remove_child(body)
	var top := g.cream_top + 8.0
	var height := g.cream_bot - 6.0 - top
	var holder := VBoxContainer.new()
	holder.name = "FrameHolder"
	holder.custom_minimum_size.x = g.iw - 12.0
	holder.mouse_filter = Control.MOUSE_FILTER_PASS
	holder.add_child(body)
	var area := SellUi.scrolled(holder, g.iw - 4.0, height, true, scroll_model, "FrameScroll", "FrameBar", 8.0, body.has_meta("dynamic_gutter"))
	area.name = "FrameArea"
	area.position = Vector2(g.ix0, top)
	area.custom_minimum_size = Vector2(g.iw, height)
	area.size = Vector2(g.iw, height)
	_layer.add_child(area)
	_content = body


## Botões redondos ao lado da placa: `left` à esquerda dela, `right` à direita (o último, colado ao X). Visual 36, toque 44.
func _mount_buttons(g: CookV2.Geo) -> void:
	_buttons.clear()
	var cy := g.fy + 64.0 * g.kf
	var left: Array = _spec.get("left", [])
	var right: Array = _spec.get("right", [])
	for i in right.size():  # o X tem centro em w - 24; o primeiro botão fica logo à esquerda dele
		_place(right[i] as Control, Vector2(g.w - 24.0 - 50.0 - i * 48.0, cy))
	for i in left.size():  # a placa tem ~156 px de largura, centrada
		_place(left[i] as Control, Vector2(g.w / 2.0 - 78.0 - 26.0 - i * 48.0, cy))


func _place(button: Control, center: Vector2) -> void:
	if button.get_parent() != null:
		button.get_parent().remove_child(button)
	button.custom_minimum_size = Vector2(TAP, TAP)
	button.size = Vector2(TAP, TAP)
	button.position = center - Vector2(TAP, TAP) / 2.0
	button.size_flags_horizontal = Control.SIZE_FILL
	_layer.add_child(button)
	_buttons.append(button)


## O Control do corpo (o `LiveBox` ou a página inteira), para teste.
## Os botões da página (`bar_tabs()`: nó, nome, ícone, ação) e, por último, Sair. O primeiro é a própria página.
func _place_bar(tall: float) -> void:
	if _bar == null:
		_bar = Control.new()
		_bar.name = "PageBar"
		_bar.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(_bar)
		ScreenBar.art(_bar)
		var list: Array = _page.call("bar_tabs")
		list.append(["CloseButton", "Sair", ScreenBar.OUT, close])
		for one: Array in list:
			var button := AlbumCard.tap_button(one[3], one[0], Vector2(84, 100))
			_bar.add_child(button)
			_tabs.append(ScreenBar.tab(button, one[1], load(one[2]) as Texture2D))
	_bar.position = Vector2(0, size.y - tall)
	_bar.size = Vector2(size.x, tall)
	(_bar.get_node("Board") as Control).size = _bar.size
	ScreenBar.place(_tabs, size.x)
	if _tabs.size() > 1:
		(_tabs[0] as ScreenTab).set_on(true)
	sync_bar()


static func sync_current() -> void:
	var panel := current()
	if panel != null:
		panel.sync_bar()


## Durante uma conversa da Laís a barra espera apagada: o toque ali não faz nada.
func sync_bar() -> void:
	if _bar == null:
		return
	var busy := str(_page.get("lesson")) != "" if "lesson" in _page else false
	for face: ScreenTab in _tabs:
		face.button.disabled = busy
		face.button.modulate.a = 0.45 if busy else 1.0


func body() -> Control:
	return _content if _page == null else _page
