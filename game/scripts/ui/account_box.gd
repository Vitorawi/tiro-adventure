class_name AccountBox
extends Control
## As telas da conta numa caixa só: entrar, criar conta, recuperar a senha, minha conta, apagar, e escolher o jogo quando há mais
## de um. Um passo por vez (`_show`), com a seta de voltar nos passos de dentro. Quem fala com o servidor é o `Cloud`; aqui só se
## mostra. Só existe com a nuvem ligada (`Cloud.on`). Nós: `AccountBox`, `Email`, `Password`, `Code`, `AccountError`, `AccountBack`,
## `SignIn`, `CreateAccount`, `SendCode`, `ChangePassword`, `Play_<jogo>`, `KeepHere`, `SignOut`, `DeleteAccount`.

const TITLES := {"entrar": "Entrar", "criar": "Criar conta", "pedir": "Nova senha", "trocar": "Nova senha", "conta": "Minha conta",
	"jogos": "Seus jogos", "apagar": "Apagar a conta", "escolher": "Qual jogo continua?"}
const BACK := {"criar": "entrar", "pedir": "entrar", "trocar": "pedir", "apagar": "conta"}
const NO_NET := "Sem internet agora."
const KEY_TOP := 30.0  # com o teclado aberto a caixa sobe até aqui: a placa do título sai um pouco por cima dela

static var _current: AccountBox
static var stand_in: Node  # testes e fotos: quem responde no lugar do `Cloud`

var frame: FrameCard
var step := ""
var busy := false
var closing := false

var _cloud: Node
var _box: VBoxContainer
var _scroll: ScrollContainer
var _error: Label
var _main_button: Button
var _email := ""
var _info: Dictionary = {}
var _key := 0.0
var _rest := 0.0
var _slide: Tween
var _fit_due := false


static func open(first: String = "") -> AccountBox:
	var host := (Engine.get_main_loop() as SceneTree).root.find_child("Main", true, false) as Control
	if host == null:
		return null
	close_current(true)
	Events.sheet_close_requested.emit()
	var card := AccountBox.new()
	card.name = "AccountBox"
	_current = card
	card._build(host, first)
	return card


## Outro aparelho andou com este jogo: a caixa pergunta qual continua.
static func ask_conflict() -> void:
	if not Cloud.conflict.is_empty():
		open("escolher")


static func current() -> AccountBox:
	return _current if is_instance_valid(_current) and not _current.closing else null


static func close_current(immediate: bool = false) -> void:
	if current() != null:
		current().close(immediate)


func close(immediate: bool = false) -> void:
	if closing:
		return
	closing = true
	_current = null
	for child: Node in _box.find_children("*", "AccountField", true, false):
		(child as AccountField).blur()
	if immediate or Motion.reduced or not is_inside_tree():
		if get_parent() != null:
			get_parent().remove_child(self)
		queue_free()
		return
	propagate_call("set_mouse_filter", [Control.MOUSE_FILTER_IGNORE])
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, Motion.POP_OUT)
	tween.tween_callback(queue_free)


func _exit_tree() -> void:
	if _current == self:
		_current = null


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE:
		_back()
		get_viewport().set_input_as_handled()


func _build(host: Control, first: String) -> void:
	_cloud = stand_in if is_instance_valid(stand_in) else Cloud
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 10
	z_as_relative = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	FrameCard.dim(self, _tap_outside)
	frame = FrameCard.new("", func() -> void: close(), true)
	add_child(frame)
	_scroll = ScrollContainer.new()
	_scroll.name = "AccountScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.body.add_child(_scroll)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	FrameCard.attach_bar(_scroll, "AccountBar")
	_box = UiKit.vbox(10)
	_box.name = "AccountContent"
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_box)
	host.add_child(self)
	_box.minimum_size_changed.connect(_queue_fit)
	Events.sheet_requested.connect(func(_title: String, _node: Control) -> void: close(true))
	Events.sheet_close_requested.connect(func() -> void: close(true))
	Events.world_requested.connect(func(_world: String, _place: String) -> void: close(true))
	if first == "":
		first = "escolher" if not _cloud.conflict.is_empty() else ("conta" if _cloud.has_account() else "entrar")
	_show(first)
	if not Motion.reduced:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.14)
		frame.position.y = _rest + 24.0
		_slide_to(_rest)


## Com o teclado aberto, tocar fora só guarda o teclado: ninguém perde o que já escreveu.
func _tap_outside() -> void:
	if _key > 0.0:
		for child: Node in _box.find_children("*", "AccountField", true, false):
			(child as AccountField).blur()
	elif not busy:
		close()


func _back() -> void:
	if busy:
		return
	if BACK.has(step):
		_show(BACK[step])
	else:
		close()


func _show(next: String) -> void:
	_remember()
	step = next
	_main_button = null
	for child: Node in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	frame.set_title(TITLES[step])
	var arrow := get_node_or_null("AccountBack")
	if arrow != null:
		remove_child(arrow)
		arrow.queue_free()
	var air := Control.new()
	air.custom_minimum_size.y = 4.0
	_box.add_child(air)
	call("_step_" + step)
	if BACK.has(step):
		BackArrow.make(self, "AccountBack", _back)
	_fit(false)


func _remember() -> void:
	var email := _field("Email")
	if email != null:
		_email = email.text.strip_edges()


# --- Os passos ---

func _step_entrar() -> void:
	_say("Seu jogo fica guardado e abre em outro celular.")
	var email := _add_field("Email", AccountField.Kind.EMAIL, "Seu e-mail", _email)
	var password := _add_field("Password", AccountField.Kind.PASSWORD, "Senha")
	_chain([email, password], _sign_in)
	_add_error()
	_main("Entrar", "SignIn", _sign_in)
	var row := UiKit.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_child(row)
	row.add_child(_link("Esqueci a senha", "ForgotPassword", _show.bind("pedir")))
	row.add_child(_link("Criar conta", "GoCreate", _show.bind("criar")))


func _step_criar() -> void:
	_say("O e-mail serve para recuperar a senha.")
	var email := _add_field("Email", AccountField.Kind.EMAIL, "Seu e-mail", _email)
	var password := _add_field("Password", AccountField.Kind.NEW_PASSWORD, "Senha, com 8 letras ou mais")
	_chain([email, password], _create)
	_add_error()
	_main("Criar conta", "CreateAccount", _create)


func _step_pedir() -> void:
	_say("Vamos mandar um código por e-mail.")
	_chain([_add_field("Email", AccountField.Kind.EMAIL, "Seu e-mail", _email)], _ask_code)
	_add_error()
	_main("Mandar código", "SendCode", _ask_code)


func _step_trocar() -> void:
	_say("Se %s tem conta, o código já está a caminho." % _email)
	var code := _add_field("Code", AccountField.Kind.CODE, "Código de 6 números")
	var password := _add_field("Password", AccountField.Kind.NEW_PASSWORD, "Nova senha, com 8 letras ou mais")
	_chain([code, password], _change)
	_add_error()
	_main("Trocar senha", "ChangePassword", _change)
	_box.add_child(_link("Mandar de novo", "SendAgain", _ask_again))


func _step_conta() -> void:
	_say(str(_info.get("conta", {}).get("email", "")), true)
	if _info.is_empty():
		_say("Procurando seus jogos...")
		_load_account()
	elif _info.has("problem"):
		_say(str(_info.problem))
	else:
		_game_cards()
	_add_error()
	var row := UiKit.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_child(row)
	row.add_child(FrameCard.button("Sair da conta", "yellow", 132.0, "SignOut", _sign_out))
	_box.add_child(_link("Apagar a conta", "GoDelete", _show.bind("apagar")))


func _step_jogos() -> void:
	_say("Você tem mais de um jogo. Qual continua?")
	_game_cards()
	_add_error()


func _step_apagar() -> void:
	_say("Some tudo o que está na nuvem, para sempre. O jogo deste celular continua aqui.")
	_chain([_add_field("Password", AccountField.Kind.PASSWORD, "Sua senha")], _delete)
	_add_error()
	_main("Apagar para sempre", "DeleteAccount", _delete, "yellow")


func _step_escolher() -> void:
	_say("Você jogou em dois celulares.")
	var other: Dictionary = _cloud.conflict
	var here_newer := SaveManager.last_text_at * 1000.0 >= float(other.get("salvo_em", 0))
	var here := {"uid": GameState.game_id, "resumo": _here(), "salvo_em": SaveManager.last_text_at * 1000.0}
	_card("Neste celular", here, "Continuar este", "KeepHere", here_newer, func(_button: Button) -> void:
		_cloud.keep_this_game()
		close())
	_card("No outro celular", other, "Continuar este", "TakeOther", not here_newer, func(button: Button) -> void:
		_bring(GameState.game_id, button))
	_add_error()


# --- O que cada botão faz ---

func _sign_in() -> void:
	_remember()
	var password := _field("Password").text
	if not _email_ok() or password == "":
		_fail("Confira o e-mail." if not _email_ok() else "Escreva a senha.")
		return
	if await _do("Entrando...", _cloud.sign_in.bind(_email, password)):
		_arrive()


func _create() -> void:
	_remember()
	var password := _field("Password").text
	if not _email_ok() or password.length() < 8:
		_fail("Confira o e-mail." if not _email_ok() else "A senha precisa de 8 letras ou mais.")
		return
	if await _do("Criando...", _cloud.create_account.bind(_email, password)):
		Events.toast_requested.emit("Conta criada!")
		_info = {}
		_show("conta")


func _ask_code() -> void:
	_remember()
	if not _email_ok():
		_fail("Confira o e-mail.")
		return
	if await _do("Mandando...", _cloud.ask_password_code.bind(_email)):
		_show("trocar")


func _ask_again() -> void:
	if await _do("", _cloud.ask_password_code.bind(_email)):
		_fail("Mandamos outro código.", false)


func _change() -> void:
	var code := _field("Code").text.strip_edges()
	var password := _field("Password").text
	if code.length() != 6 or not code.is_valid_int() or password.length() < 8:
		_fail("A senha precisa de 8 letras ou mais." if code.length() == 6 and code.is_valid_int() else "O código tem 6 números.")
		return
	if await _do("Trocando...", _cloud.change_password.bind(_email, code, password)):
		Events.toast_requested.emit("Senha trocada!")
		_arrive()


## Acabou de entrar: se a conta já tinha outro jogo, pergunta qual continua.
func _arrive() -> void:
	busy = true
	await _fetch()
	if closing:
		return
	busy = false
	var others := _games().filter(func(game: Dictionary) -> bool: return str(game.uid) != GameState.game_id and int(game.get("rev", 0)) > 0)
	_show("conta" if others.is_empty() else "jogos")


func _load_account() -> void:
	await _fetch()
	if not closing and step == "conta":
		_show("conta")


func _fetch() -> void:
	var answer: Dictionary = await _cloud.account()
	_info = answer if int(answer.get("status", 0)) == 200 else {"problem": NO_NET if int(answer.get("status", 0)) == 0 else "Não deu para ver seus jogos agora."}


func _sign_out() -> void:
	if busy:
		return
	busy = true
	await _cloud.sign_out()
	if closing:
		return
	busy = false
	_info = {}
	Events.toast_requested.emit("Você saiu da conta")
	_show("entrar")


func _delete() -> void:
	var password := _field("Password").text
	if password == "":
		_fail("Escreva a senha.")
	elif await _do("Apagando...", _cloud.delete_account.bind(password)):
		_info = {}
		Events.toast_requested.emit("Conta apagada")
		close()


## Traz o jogo da nuvem e recomeça a tela com ele, como na troca de save.
func _bring(uid: String, button: Button) -> void:
	_main_button = button
	if await _do("Abrindo...", _cloud.bring_game.bind(uid)):
		close(true)
		SettingsPanel._restart()


## Faz o pedido com o botão dizendo o que está acontecendo. Devolve true se deu certo; senão a frase aparece em vermelho.
func _do(caption: String, act: Callable) -> bool:
	if busy:
		return false
	busy = true
	_error.text = ""
	var button := _main_button
	var before := button.text if button != null else ""
	if button != null and caption != "":
		button.text = caption
	var problem: String = await act.call()
	if not is_instance_valid(self) or closing:
		return false
	busy = false
	if is_instance_valid(button):
		button.text = before
	if problem != "":
		_fail(problem)
	return problem == ""


# --- Peças ---

func _say(value: String, strong: bool = false) -> void:
	if value == "":
		return
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", preload("res://assets/fonts/font_body.tres"))
	label.add_theme_font_size_override("font_size", 17 if strong else 16)
	label.add_theme_color_override("font_color", Palette.WOOD_INK if strong else Palette.INK_SOFT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(label)


func _add_field(node_name: String, kind: AccountField.Kind, hint: String, value: String = "") -> AccountField:
	var field := AccountField.make(node_name, kind, hint)
	_box.add_child(field)
	field.text = value
	return field


func _field(node_name: String) -> AccountField:
	return _box.get_node_or_null(node_name) as AccountField


## Enter (ou "Seguinte" do teclado) passa ao próximo campo; no último, faz o que o botão faz.
func _chain(fields: Array, act: Callable) -> void:
	for i in fields.size():
		(fields[i] as AccountField).submitted.connect((fields[i + 1] as AccountField).focus if i + 1 < fields.size() else act)


## A linha do erro já tem o lugar dela: nada pula quando a frase aparece.
func _add_error() -> void:
	_error = Label.new()
	_error.name = "AccountError"
	_error.custom_minimum_size.y = 20.0
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_error.add_theme_font_override("font", preload("res://assets/fonts/font_body.tres"))
	_error.add_theme_font_size_override("font_size", 14)
	_error.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_error)


func _fail(phrase: String, bad: bool = true) -> void:
	_error.add_theme_color_override("font_color", Palette.ALERT_INK if bad else Palette.GO_INK)
	_error.text = phrase
	if bad:
		Motion.shake(_error)


func _main(caption: String, node_name: String, act: Callable, kind: String = "green") -> void:
	_main_button = FrameCard.button(caption, kind, 200.0, node_name, act)
	_box.add_child(_main_button)


func _link(caption: String, node_name: String, act: Callable) -> Button:
	var button := BagUi.plain_button(func() -> void:
		if not busy:
			act.call())
	button.name = node_name
	button.theme = HomeUi.theme(15, Palette.WOOD_INK)
	button.text = caption
	button.custom_minimum_size = Vector2(FrameCard.text_w(caption, 15) + 16.0, FrameCard.TAP)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.draw.connect(func() -> void:
		var half := FrameCard.text_w(caption, 15) / 2.0
		var y := button.size.y / 2.0 + 11.0
		button.draw_line(Vector2(button.size.x / 2.0 - half, y), Vector2(button.size.x / 2.0 + half, y), Color(Palette.WOOD_INK, 0.45), 1.5))
	return button


func _games() -> Array:
	return (_info.get("jogos", []) as Array).filter(func(game: Dictionary) -> bool: return not _cloud.is_gone(str(game.uid)))


func _game_cards() -> void:
	var here: Dictionary = {"uid": GameState.game_id, "resumo": _here()}
	for game: Dictionary in _games():
		if str(game.uid) == GameState.game_id:
			here["visto_em"] = game.get("visto_em", 0)
	_card("Neste celular", here, "Continuar" if step == "jogos" else "", "KeepHere", step == "jogos", func(_button: Button) -> void: close())
	for game: Dictionary in _games():
		if str(game.uid) != GameState.game_id and int(game.get("rev", 0)) > 0:
			_card("Na nuvem", game, "Continuar" if step == "jogos" else "Jogar", "Play_" + str(game.uid).left(8), false,
				func(button: Button) -> void: _bring(str(game.uid), button))


## Um jogo: o Tiro daquela fase, onde a pessoa está, quando jogou e o botão.
func _card(place: String, game: Dictionary, caption: String, node_name: String, green: bool, act: Callable) -> void:
	var resumo := summary(game)
	var panel := FrameCard.card("Game_" + node_name, green, 10.0, 8.0)
	_box.add_child(panel)
	var row := UiKit.hbox(10)
	panel.add_child(row)
	var phase := phase_row(str(resumo.get("fase", "")))
	var pic := TextureRect.new()
	pic.texture = _whole(DogArt.still(str(DogArt.stage(str(phase.id)).home)))
	pic.custom_minimum_size = Vector2(64, 72)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = UiKit.filter_for(pic.texture)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(pic)
	var words := UiKit.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	var at := float(game.get("salvo_em", game.get("visto_em", 0))) / 1000.0
	words.add_child(StepCardUi.wood(str(phase.name), 17))
	for line: String in ["Capítulo %d · %d moedas" % [int(resumo.get("capitulo", 1)), int(resumo.get("moedas", 0))],
			place + (", " + when(at) if at > 0.0 else "")]:
		var label := Label.new()
		label.text = line
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_override("font", preload("res://assets/fonts/font_body.tres"))
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_color", Palette.INK_SOFT)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(label)
	if caption != "":
		var button: Button
		button = FrameCard.button(caption, "green" if green else "yellow", 84.0, node_name, func() -> void:
			if not busy:
				act.call(panel.find_child(node_name, true, false)))
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var gap := Control.new()
		gap.custom_minimum_size.y = 4.0
		words.add_child(gap)
		words.add_child(button)


## Só o cachorro, sem a folga transparente em volta do desenho.
static func _whole(texture: Texture2D) -> Texture2D:
	var picture := texture.get_image() if texture != null else null
	if picture == null:
		return texture
	if picture.is_compressed():
		picture.decompress()
	var cut := AtlasTexture.new()
	cut.atlas = texture
	cut.region = picture.get_used_rect()
	return cut


static func summary(game: Dictionary) -> Dictionary:
	var value: Variant = game.get("resumo", {})
	if value is String:
		value = JSON.parse_string(value)
	return value if value is Dictionary else {}


static func phase_row(id: String) -> Dictionary:
	for phase: Dictionary in Database.growth.phases:
		if str(phase.id) == id:
			return phase
	return Database.growth.phases[0]


func _here() -> Dictionary:
	return {"capitulo": GameState.progress.chapter_index(), "fase": GameState.growth.phase, "moedas": GameState.coins}


## "hoje às 14:20", "ontem às 9:05" ou "dia 28/12", no horário do aparelho.
static func when(unix: float) -> String:
	var bias := int(Time.get_time_zone_from_system().bias) * 60
	var then := int(unix) + bias
	var days := floori((Time.get_unix_time_from_system() + bias) / 86400.0) - floori(then / 86400.0)
	var parts := Time.get_datetime_dict_from_unix_time(then)
	if days <= 1:
		return "%s às %d:%02d" % ["ontem" if days == 1 else "hoje", parts.hour, parts.minute]
	return "dia %d/%d" % [parts.day, parts.month]


func _email_ok() -> bool:
	var at := _email.find("@")
	return at > 0 and _email.rfind(".") > at + 1 and not _email.ends_with(".") and not _email.contains(" ")


# --- Lugar na tela ---

func _process(_delta: float) -> void:
	var key := 0.0
	for child: Node in _box.find_children("*", "AccountField", true, false):
		if (child as AccountField).is_on():
			key = AccountField.keyboard()
	if absf(key - _key) > 1.0:
		_key = key
		_fit(true)


func _queue_fit() -> void:
	if not _fit_due and not closing:
		_fit_due = true
		_fit.call_deferred(true)


## Sem teclado, no meio da faixa livre. Com teclado, a caixa sobe para caber inteira acima dele.
func _fit(slide: bool) -> void:
	_fit_due = false
	if closing:
		return
	_box.custom_minimum_size.x = FrameCard.inner_width()
	var wanted := _box.get_combined_minimum_size().y
	frame.fit(minf(wanted, FrameCard.max_content()))
	_rest = FrameCard.rest_y(frame.size.y)
	if _key > 0.0:
		var free := FrameCard.screen().y - _key - 8.0
		if frame.size.y > free - KEY_TOP:
			frame.fit(maxf(FrameCard.MIN_CONTENT, minf(wanted, free - KEY_TOP - (frame.size.y - frame.content_height()))))
		_rest = clampf(_rest, KEY_TOP, maxf(KEY_TOP, free - frame.size.y))
	frame.position.x = FrameCard.rest_x()
	if slide and not Motion.reduced:
		_slide_to(_rest)
	else:
		frame.position.y = _rest


func _slide_to(y: float) -> void:
	if _slide != null:
		_slide.kill()
	_slide = create_tween()
	_slide.tween_property(frame, "position:y", y, Motion.SHEET_IN).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
