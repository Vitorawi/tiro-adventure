class_name Notice
extends Node
## Central de avisos: um aviso por vez, SEMPRE no alto e sempre na mesma faixa, em qualquer tela. Com a faixa do topo livre
## ele sai nela (`NextStep`, que vira e depois volta ao passo); com ela coberta (cozinha, banca, folha, painel), sai igualzinho
## no nó `TopNotice`, no mesmo lugar. `text_on_screen()`/`node_on_screen()` valem para os dois. Quatro tipos de aviso no jogo:
## 1) no lugar, sem texto (✓ na pílula do passo, pop do potinho, ícone voando ao avatar, selos das abas);
## 2) balão do Tiro (`Events.tiro_said`, na tela do Tiro e sobre ele no mapa);
## 3) texto (`error`, `info`): erro entra na hora; `info` NÃO faz fila: o novo substitui o que está na tela e a
##    fila guarda no máximo um (o último);
## 4) conquista (`gold`): a faixa dourada, com desenho grande e festa.
## Prioridade: erro > conquista > momento > foto > info. Nada aparece com cartão modal aberto.

const KINDS: Array[String] = ["error", "gold", "moment", "photo", "info"]
const HOLD := {"error": 2.0, "gold": 3.0, "moment": 1.0, "photo": 2.4, "info": 2.0}
const GOLD_WITH_BUTTON := 4.6  # dá tempo de ler e de tocar em "Ver"
const TOP_WIDTH := 344.0
const FADE := 0.3

## Chamado pela casca: `true` enquanto um cartão ou a fila de cartões ocupa a tela.
var blocked: Callable = Callable()
## Chamado pela casca: `true` quando a tela do Tiro está aberta (o aviso `info_away` fica quieto: o balão dele já pede).
var on_pet_screen: Callable = Callable()
## Verdadeiro durante um minijogo de tela cheia (quintal, aula de truques): avisos de info não aparecem por cima dele.
var in_minigame: Callable = Callable()
## Chamado pela casca: `true` quando o aviso pode sair na faixa do topo.
var in_strip: Callable = Callable()
## Chamado pela casca: `bottom_y(altura) -> float` = y onde o momento (o ícone que voa ao avatar) começa, acima das abas.
var bottom_y: Callable = Callable()

var _host: Control
var _hud: Hud
var _moment: PanelContainer
var _moment_icon: TextureRect
var _moment_text: Label
var _queue: Array[Dictionary] = []
var _current: Dictionary = {}
var _tween: Tween
var _tap: Callable = Callable()
var _on_strip := false  # o aviso atual está na faixa do topo
var _top: Button        # a faixa própria, para quando a do topo está coberta
var _top_strip: SpeakerStrip


func _init() -> void:
	name = "Notice"
	process_priority = 100


## Abriu ou fechou uma tela no meio do aviso: ele troca de faixa sem sair do lugar.
func _process(_delta: float) -> void:
	if _current.is_empty() or not _on_screen():
		return
	if _on_strip:
		if not _strip_free():
			_leave_strip()
			_show_text()
	elif str(_current.kind) == "moment":
		_place_moment()
	elif _strip_free():
		_top.hide()
		_show_text()


## A casca entrega o que o aviso precisa: ela mesma e o HUD.
func setup(host: Control, hud: Hud) -> void:
	_host = host
	_hud = hud
	_hud.next_step.notice_tapped.connect(_on_strip_tap)
	_build_moment()
	_build_top()
	Events.toast_requested.connect(func(text: String) -> void: notify("info", text))
	Events.notice_requested.connect(func(kind: String, text: String, item: String) -> void:
		notify(kind, text, _icon_for(item),
			TaskHelp.open.bind("item", item) if kind == "error" and item != "" else Callable()))
	var timer := Timer.new()
	timer.wait_time = 0.1
	timer.autostart = true
	timer.timeout.connect(_pump)
	add_child(timer)


## Ícone do aviso: item/coleção comum ou, com "friend:<id>", o rostinho do amigo.
func _icon_for(item: String) -> Texture2D:
	if item == "":
		return null
	if item.begins_with("friend:"):
		var portrait := str(GameState.friend_def(item.trim_prefix("friend:")).get("portrait", ""))
		return load(portrait) as Texture2D if portrait != "" and ResourceLoader.exists(portrait) else null
	return Database.item_icon(item)


func _build_moment() -> void:
	_moment = PanelContainer.new()
	_moment.name = "MomentNotice"
	_moment.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moment.visible = false
	_moment.add_theme_stylebox_override("panel", _pill(Palette.WOOD_INSET))
	var row := UiKit.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moment_icon = UiKit.icon(null, 28)
	_moment_icon.name = "MomentIcon"
	row.add_child(_moment_icon)
	_moment_text = StepCardUi.wood("", 17)
	_moment_text.name = "MomentText"
	row.add_child(_moment_text)
	_moment.add_child(row)
	_moment.z_index = 12
	_host.add_child(_moment)


## A faixa por cima da tela aberta: o mesmo desenho, no mesmo lugar.
func _build_top() -> void:
	_top = Button.new()
	_top.name = "TopNotice"
	_top.focus_mode = Control.FOCUS_NONE
	for style_name: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		_top.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	_top.size = Vector2(TOP_WIDTH, SpeakerStrip.BASE_HEIGHT)
	_top.z_index = 12
	_top.visible = false
	_top_strip = SpeakerStrip.new()
	_top_strip.name = "TopStrip"
	_top.add_child(_top_strip)
	_top_strip.height_changed.connect(func(height: float) -> void: _top.size.y = height)
	_top_strip.action_pressed.connect(func(_kind: String) -> void: _use_tap())
	_top.pressed.connect(_use_tap)
	_host.add_child(_top)


func _pill(color: Color) -> StyleBoxFlat:
	var style := UiKit.surface(color, 22)
	style.border_color = Color("c9935f")
	style.set_border_width_all(2)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


## Põe um aviso na fila. `kind` desconhecido vira "info". `on_tap` só vale para o aviso tocável (foto, erro com item).
## `look` enfeita a conquista: {tag: plaquinha embaixo do desenho, btn_text: botão que chama `on_tap`}.
func notify(kind: String, text: String, icon: Texture2D = null, on_tap: Callable = Callable(), look: Dictionary = {}) -> void:
	if kind == "info_away":
		if on_pet_screen.is_valid() and bool(on_pet_screen.call()):
			return
		kind = "info"
	if kind not in KINDS:
		kind = "info"
	# A lagoa guarda o aviso (a casca bloqueia a fila) e mostra depois de fechar.
	if kind == "info" and in_minigame.is_valid() and bool(in_minigame.call()) and not LakeGame.running():
		return
	# Sem repetir: o mesmo aviso (tipo + texto) já na fila é descartado; se já está na tela, só renova a espera e dá
	# um pulinho (ex.: colher vários canteiros com o silo cheio avisa uma vez, não uma por canteiro).
	for waiting in _queue:
		if str(waiting.kind) == kind and str(waiting.text) == text:
			return
	if not _current.is_empty() and _on_screen() and str(_current.kind) == kind and str(_current.text) == text:
		_renew_current()
		return
	var entry := {"kind": kind, "text": text, "icon": icon, "tap": on_tap, "look": look}
	# Sem fila que escalona: um aviso de info esperando é trocado pelo mais novo.
	if kind == "info":
		for i in range(_queue.size() - 1, -1, -1):
			if str(_queue[i].kind) == "info":
				_queue.remove_at(i)
	var rank := KINDS.find(kind)
	var at := _queue.size()
	for i in _queue.size():
		if KINDS.find(str(_queue[i].kind)) > rank:
			at = i
			break
	_queue.insert(at, entry)
	# Erro entra na hora no lugar do que estiver na tela.
	if kind == "error" and not _current.is_empty() and str(_current.kind) != "error":
		_replace_current()
	# Info novo (ou conquista) troca o info que está na tela, em vez de esperar atrás dele.
	elif not _current.is_empty() and _on_screen() and str(_current.kind) == "info" and kind in ["info", "gold"]:
		_replace_current()
	_pump()


func _renew_current() -> void:
	var kind := str(_current.kind)
	if kind != "moment":
		(_hud.next_step.strip if _on_strip else _top_strip).bounce()
	_start_hold(kind)


## O que está na tela agora, ou "" (para testes).
func showing() -> String:
	return str(_current.get("kind", "")) if not _current.is_empty() and _on_screen() else ""


## Texto do aviso que está na tela, ou "".
func text_on_screen() -> String:
	return "" if showing() == "" else str(_current.text)


## Controle que está mostrando o aviso (a faixa da home, a de cima de tudo ou a pílula do momento), ou null.
func node_on_screen() -> Control:
	if showing() == "":
		return null
	if _on_strip:
		return _hud.next_step
	return _moment if str(_current.kind) == "moment" else _top


func _strip_free() -> bool:
	return in_strip.is_valid() and bool(in_strip.call())


func _leave_strip() -> void:
	if _on_strip:
		_on_strip = false
		_hud.next_step.clear_notice()


func queued() -> int:
	return _queue.size()


## Encerra o aviso atual já (a fila anda). Usado pelo teste e quando o aviso some por fora.
func finish_current() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	_moment.visible = false
	_leave_strip()
	if _top.visible:
		_top_strip.leave(_top.hide)
	_current = {}
	_tap = Callable()
	_pump()


## Tira da tela e da fila os avisos com esta etiqueta (a pessoa já está vendo aquilo).
func drop(tag: String) -> void:
	_queue.assign(_queue.filter(func(entry: Dictionary) -> bool: return str((entry.get("look", {}) as Dictionary).get("tag", "")) != tag))
	if str((_current.get("look", {}) as Dictionary).get("tag", "")) == tag:
		finish_current()


func _on_screen() -> bool:
	if _current.is_empty():
		return false
	if _on_strip:
		return true
	return _moment.visible if str(_current.kind) == "moment" else _top.visible


func _replace_current() -> void:
	var old := _current
	if _tween:
		_tween.kill()
		_tween = null
	_moment.visible = false
	_top.hide()
	_leave_strip()
	_current = {}
	if str(old.kind) in ["moment", "photo", "gold"]:
		_queue.push_front(old)


## Uma tela cheia abriu por cima: o aviso que estava saindo volta para a frente da fila e aparece depois dela.
func step_aside() -> void:
	if _current.is_empty() or str(_current.kind) == "error":
		return
	var old := _current
	_replace_current()
	if _queue.is_empty() or _queue[0] != old:
		_queue.push_front(old)


## A tela cheia fechou: o que esperava pode sair.
func resume() -> void:
	_pump()


func _pump() -> void:
	if not _current.is_empty():
		if _on_screen():
			return
		_current = {}
	if _queue.is_empty():
		return
	if blocked.is_valid() and bool(blocked.call()):
		# Cartão aberto: só o erro urgente passa por cima de nada (a regra vale para todos).
		return
	if (SeedBox.current() != null or (PlayBox.current() != null and PlayBox.current().kind != "orchard") or WalkBox.current() != null or MarketStall.current() != null) and str(_queue[0].kind) != "error":
		return  # caixa (sementes, brincar, passeios) ou banca aberta: só o erro aparece; o resto espera
	_current = _queue.pop_front()
	if str(_current.kind) == "moment":
		_show_moment()
	else:
		_show_text()


## Na faixa o aviso leva sempre um desenho grande: o do item ou o do tipo.
func _show_text() -> void:
	var kind := str(_current.kind)
	var text := str(_current.text)
	var icon: Texture2D = _current.icon
	_tap = _current.tap
	if icon == null:
		if kind == "photo":
			icon = load(HomeUi.DIR + "codex_icon_album.png")
		elif text.begins_with("Missão concluída"):
			icon = load(HomeUi.DIR + "step_done.png")
		else:
			icon = load(HomeUi.DIR + "home_tab_pet.png")
	var data := {"text": text, "icon": icon, "tone": "bad" if kind == "error" else ("gold" if kind == "gold" else "")}
	if kind == "error":
		data["tint"] = ["#ffe4dc", "#ffb4a2"]
		Haptics.error()
	elif kind == "gold":
		data["look"] = _gold_look()
		_cheer_haptic()
	_on_strip = _strip_free()
	if _on_strip:
		_hud.next_step.show_notice(data)
	else:
		_show_on_top(NextStep.notice_content(data))
	_start_hold(kind)


## A faixa do topo está coberta: a mesma, por cima da tela aberta. Só pega o dedo quando há o que tocar.
func _show_on_top(content: Dictionary) -> void:
	_top.position = Vector2(roundf((_host.size.x - TOP_WIDTH) / 2.0), NextStep.POS.y)
	_top.mouse_filter = Control.MOUSE_FILTER_STOP if _tap.is_valid() else Control.MOUSE_FILTER_IGNORE
	_top.move_to_front()  # o toque segue a ordem na árvore: sem isto a tela aberta depois pega o dedo
	_top.show()
	_top_strip.staying()
	_top_strip.reset()
	_top_strip.set_content(content)


## O jeito dourado: desenho grande com raios, festa na chegada, plaquinha e botão se quem avisou pediu.
func _gold_look() -> Dictionary:
	var look: Dictionary = _current.look
	var icon: Texture2D = _current.icon
	if icon == null:
		icon = load("res://assets/sprites/ui/horta/star.png")
	var pixel := UiKit.is_pixel(icon)
	var button := str(look.get("btn_text", ""))
	return {"gold": true, "cheer": true, "tone": "gold", "notice": true, "tag": str(look.get("tag", "")),
		"item": icon if pixel else null, "picture": null if pixel else icon,
		"btn": "open" if button != "" else "", "btn_text": button}


## A festa da faixa já vibra; parada (Menos animação), quem vibra é o aviso.
func _cheer_haptic() -> void:
	if Motion.reduced:
		Haptics.success()


func _on_strip_tap() -> void:
	if _on_strip:
		_use_tap()


func _use_tap() -> void:
	if _current.is_empty():
		return
	var tap := _tap
	_tap = Callable()
	finish_current()
	if tap.is_valid():
		tap.call()


## O tempo de leitura: a faixa anima sozinha a chegada e a saída.
func _start_hold(kind: String) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	var button := kind == "gold" and str(_current.look.get("btn_text", "")) != ""
	_tween.tween_interval((GOLD_WITH_BUTTON if button else float(HOLD[kind])) + FADE)
	_tween.tween_callback(finish_current)


## O momento fica embaixo, acima da barra de abas, folha ou bandeja, de onde o ícone voa ao avatar.
func _place_moment() -> void:
	_moment.position = Vector2(roundf((_host.size.x - _moment.size.x) / 2.0), roundf(_target_y(_moment.size.y)))


func _target_y(height: float) -> float:
	var bottom := float(bottom_y.call(height)) if bottom_y.is_valid() else _host.size.y - 100.0
	return bottom - height


func _show_moment() -> void:
	_moment_icon.texture = _current.icon
	_moment_text.text = str(_current.text)
	_moment.visible = true
	_moment.modulate.a = 1.0
	_moment.reset_size()
	_place_moment()
	Motion.pop_in(_moment)
	Haptics.success()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(0.0 if Motion.reduced else float(HOLD.moment))
	_tween.tween_callback(func() -> void:
		_fly_moment_icon()
		finish_current())

## Momento sem texto: o ícone do pilar voa de baixo até o avatar do HUD, que dá um pulinho (sem pílula de aviso).
func fly_to_avatar(texture: Texture2D) -> void:
	if not is_instance_valid(_hud):
		return
	Haptics.success()
	if Motion.reduced:
		Motion.bounce(_hud.avatar_button)
		return
	var token := UiKit.icon(texture, 28)
	token.name = "FlyingMoment"
	token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	token.z_index = 20
	_host.add_child(token)
	var from := Vector2(_host.size.x / 2.0 - 14.0, float(bottom_y.call(44.0)) - 60.0 if bottom_y.is_valid() else _host.size.y - 160.0)
	var target := _hud.avatar_button.get_global_rect().get_center()
	Motion.fly_arc(token, from, target - token.size / 2.0, Motion.SLIDE * 2.0).tween_callback(func() -> void:
		token.queue_free()
		if is_instance_valid(_hud):
			Motion.bounce(_hud.avatar_button))


## O ícone do momento voa até o avatar, que dá um pulinho.
func _fly_moment_icon() -> void:
	if Motion.reduced or not is_instance_valid(_hud):
		return
	var target := _hud.avatar_button.get_global_rect().get_center()
	var token := UiKit.icon(_moment_icon.texture, 28)
	token.name = "FlyingMoment"
	token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	token.z_index = 20
	_host.add_child(token)
	token.global_position = _moment_icon.get_global_rect().position
	var tween := token.create_tween()
	tween.tween_property(token, "global_position", target - token.size / 2.0, Motion.SLIDE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		token.queue_free()
		Motion.bounce(_hud.avatar_button))
