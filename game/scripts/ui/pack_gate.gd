class_name PackGate
extends Control
## Portão dos minijogos: `PackGate.open(pacotes, on_ready, on_cancel)`. Com a arte pronta (`Packs`), `on_ready` é chamado
## na hora, sem criar nó. Senão abre um cartão v2 pequeno com o nome do pacote, a barra do download e "Cancelar"; na falha,
## "Tentar de novo" e "Fechar". `on_cancel` roda quando a pessoa desiste (ex.: devolver a câmera da lagoa).

static var _current: PackGate

var packs: Array = []
var on_ready := Callable()
var on_cancel := Callable()

var _ticket := 0
var _closing := false
var _frame: FrameCard
var _box: VBoxContainer
var _bar: YardBallUi.Bar
var _percent: Label
var _fraction: Dictionary = {}


static func open(names: Array, ready: Callable, cancel: Callable = Callable()) -> void:
	if Packs.has_all(names):
		ready.call()
		return
	if is_instance_valid(_current) and not _current._closing:
		if _current.packs == names:
			return  # toque repetido: o mesmo download continua
		_current._quit()
	var gate := PackGate.new()
	gate.name = "PackGate"
	gate.packs = names.duplicate()
	gate.on_ready = ready
	gate.on_cancel = cancel
	_current = gate
	var root := (Engine.get_main_loop() as SceneTree).root
	var host := root.get_node_or_null("Main")
	(host if host != null else root).add_child(gate)


static func current() -> PackGate:
	return _current if is_instance_valid(_current) and not _current._closing else null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 11  # acima das telas e das folhas, abaixo dos avisos
	z_as_relative = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	FrameCard.dim(self)
	_frame = FrameCard.new(_title(), Callable(), false)
	add_child(_frame)
	# Cartão baixo: o miolo da moldura encolhe muito na vertical e, com mipmaps, as laterais ficariam borradas.
	(_frame.get_node("Art") as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_box = UiKit.vbox(10)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_frame.body.add_child(_box)
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Packs.progress.connect(_on_progress)
	_download()


func _exit_tree() -> void:
	if Packs.progress.is_connected(_on_progress):
		Packs.progress.disconnect(_on_progress)
	if _ticket != 0:
		Packs.forget(_ticket)
		_ticket = 0
	if _current == self:
		_current = null


func _title() -> String:
	return Packs.title(str(packs[0])) if not packs.is_empty() else "Baixando"


func _clear() -> void:
	for child: Node in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	_bar = null
	_percent = null


func _line(text: String, px: int, node_name: String) -> Label:
	var label := StepCardUi.wood(text, px)
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = FrameCard.inner_width()  # sem largura, a quebra de linha pede uma altura enorme
	_box.add_child(label)
	return label


func _place() -> void:
	_frame.fit(_box.get_combined_minimum_size().y + 4.0)
	_frame.position = Vector2(FrameCard.rest_x(), FrameCard.rest_y(_frame.size.y))


func _download() -> void:
	_clear()
	_line("Baixando a brincadeira...", 16, "PackMessage")
	_bar = YardBallUi.Bar.new(18.0, FrameCard.inner_width() - 24.0)
	_bar.name = "PackProgress"
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(_bar)
	_percent = _line("0%", 16, "PackPercent")
	_box.add_child(FrameCard.button("Cancelar", "yellow", 150.0, "PackCancel", _quit))
	_fraction.clear()
	_place()
	_ticket = Packs.ensure(packs, _finish, _failed)


func _on_progress(pack: String, fraction: float) -> void:
	if _bar == null or not pack in packs:
		return
	_fraction[pack] = fraction
	var total := 0.0
	var done := 0.0
	for name_id: Variant in packs:
		var size_bytes := float(Packs.bytes(str(name_id)))
		total += size_bytes
		done += size_bytes * (1.0 if Packs.ready_now(str(name_id)) else float(_fraction.get(name_id, 0.0)))
	var ratio := done / maxf(total, 1.0)
	_bar.ratio = ratio
	_percent.text = "%d%%" % floori(ratio * 100.0)


func _failed(_reason: String) -> void:
	_ticket = 0
	Haptics.error()
	_clear()
	_line("Precisa de internet na primeira vez", 17, "PackMessage")
	_box.add_child(FrameCard.button("Tentar de novo", "green", 180.0, "PackRetry", _download))
	_box.add_child(FrameCard.button("Fechar", "yellow", 130.0, "PackClose", _quit))
	_place()


## Tudo montado: o cartão sai da árvore antes de o minijogo abrir.
func _finish() -> void:
	if _closing:
		return
	_ticket = 0
	var ready := on_ready
	_leave()
	if ready.is_valid():
		ready.call()


func _quit() -> void:
	if _closing:
		return
	var cancel := on_cancel
	_leave()
	if cancel.is_valid():
		cancel.call()


func _leave() -> void:
	_closing = true
	if get_parent() != null:
		get_parent().remove_child(self)
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE and not _closing:
		get_viewport().set_input_as_handled()
		_quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and not _closing:
		_quit()
