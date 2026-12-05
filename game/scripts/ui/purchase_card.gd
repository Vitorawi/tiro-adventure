class_name PurchaseCard
extends Control
## Janela de COMPRA (construção, ampliação, terreno) no padrão v2: a `FrameCard` do tamanho do conteúdo, centrada entre o HUD e a
## barra de abas, com o fundo escurecido que fecha ao tocar fora. O conteúdo vem pronto (um `LiveBox` que se refaz sozinho a cada
## mudança do estado) e mora numa rolagem dentro do corpo; só rola se não couber na faixa livre.
##
## Abre pelo mesmo caminho de sempre: `Events.sheet_requested(título, conteúdo)` com o conteúdo marcado com a meta `frame_card`
## (a `Sheet` encaminha para cá). Fecha com o X, ao tocar fora, Esc, `sheet_close_requested`, outra folha ou viagem entre mundos.
## Nenhuma regra mora aqui.

static var _current: PurchaseCard

var frame: FrameCard
var content: Control
var closing := false

var _scroll: ScrollContainer
var _rest_y := 0.0
var _fit_pending := false


## Abre a janela (uma só por vez). Devolve null sem a casca (teste isolado): a `Sheet` comum assume.
static func open(title: String, content_node: Control) -> PurchaseCard:
	var tree := Engine.get_main_loop() as SceneTree
	var host := tree.root.find_child("Main", true, false) as Control
	if host == null:
		return null
	if is_instance_valid(_current):
		_current.close(true)
	Events.sheet_close_requested.emit()
	var card := PurchaseCard.new()
	card.name = "PurchaseCard"
	_current = card
	card._build(host, title, content_node)
	return card


static func current() -> PurchaseCard:
	return _current if is_instance_valid(_current) and not _current.closing else null


static func close_current(immediate: bool = false) -> void:
	var card := current()
	if card != null:
		card.close(immediate)


func close(immediate: bool = false) -> void:
	if closing:
		return
	closing = true
	if _current == self:
		_current = null
	for pair: Array in [[Events.sheet_requested, _on_sheet], [Events.sheet_close_requested, _on_close], [Events.world_requested, _on_world]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])
	if immediate or Motion.reduced or not is_inside_tree():
		if get_parent() != null:
			get_parent().remove_child(self)  # sai da árvore já: o nome fica livre para a próxima janela
		queue_free()
		return
	propagate_call("set_mouse_filter", [Control.MOUSE_FILTER_IGNORE])  # saindo: o fundo escuro já não segura toques
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, Motion.POP_OUT)
	tween.tween_callback(queue_free)


func _exit_tree() -> void:
	if _current == self:
		_current = null


func _on_sheet(_title: String, _node: Control) -> void:
	close(true)


func _on_close() -> void:
	close(true)


func _on_world(_world: String, _place: String) -> void:
	close(true)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


func _build(host: Control, title: String, content_node: Control) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 10
	z_as_relative = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	FrameCard.dim(self, func() -> void: close())
	frame = FrameCard.new(title, func() -> void: close(), true)
	add_child(frame)
	_scroll = ScrollContainer.new()
	_scroll.name = "PurchaseScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	frame.body.add_child(_scroll)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	FrameCard.attach_bar(_scroll, "PurchaseBar")
	content = content_node
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(content)
	host.add_child(self)
	_fit()
	content.minimum_size_changed.connect(_queue_fit)
	Events.sheet_requested.connect(_on_sheet)
	Events.sheet_close_requested.connect(_on_close)
	Events.world_requested.connect(_on_world)
	if not Motion.reduced:
		modulate.a = 0.0
		var tween := create_tween().set_parallel(true)
		tween.tween_property(self, "modulate:a", 1.0, 0.14)
		frame.position.y = _rest_y + 24.0
		tween.tween_property(frame, "position:y", _rest_y, Motion.SHEET_IN).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _queue_fit() -> void:
	if _fit_pending or closing:
		return
	_fit_pending = true
	_fit.call_deferred()


## A moldura tem a altura do conteúdo (limitada à faixa livre) e fica centrada na vertical.
func _fit() -> void:
	_fit_pending = false
	if closing or not is_instance_valid(frame):
		return
	content.custom_minimum_size.x = FrameCard.inner_width()
	var wanted := content.get_combined_minimum_size().y
	frame.fit(minf(wanted, FrameCard.max_content()))
	_rest_y = FrameCard.rest_y(frame.size.y)
	frame.position = Vector2(FrameCard.rest_x(), _rest_y)
