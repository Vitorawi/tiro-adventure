class_name NextStep
extends Button
## A faixa "o jogo fala" (abaixo da linha 1 do HUD): uma coisa por vez, dita por quem pede, com um botão.
## A ordem é a do `QuestBoard.line()`: caixinha do capítulo, prêmio esperando (dourada, Pegar), presente para o Tiro,
## novidade ("A Praça abriu!") e o pedido da vez. Nada disso trava a tela: a faixa espera o toque.
## Os avisos (`Notice`) e a fala das lições (`show_voice`) usam a mesma faixa: aviso > fala > linha.
## O desenho é do `SpeakerStrip`; aqui só se lê o jogo, e quem o muda é o toque (`QuestActions`, `GameState`).

signal notice_tapped
signal voice_next  ## tocou em "Entendi" na fala de uma lição

const POS := Vector2(8.0, 86.0)
const HEIGHT := 58.0
const MAX_WIDTH := 400.0
const DOUBLE_TAP_MSEC := 500  # o segundo toque não aciona o que nasceu no mesmo lugar
const RELAY := 2.7            # vários prêmios de pessoas diferentes: uma por vez na frente
const PRIZE_CALM := 8000      # as lições esperam a pessoa pegar o prêmio (ms), no máximo isso
const NEWS_CALM := 4000       # ... e ler a novidade
const NEWS_SEEN := 1500       # novidade à vista por este tempo: fazer outra coisa já a dispensa
const NEWS_LAST := 12.0       # sem toque nenhum, ela dá lugar ao pedido (s)
const HAND_AFTER := 2.3       # a mãozinha aponta o Pegar, só nas primeiras vezes
const HAND_TIMES := 3
const TIRO_TINT := ["#fff3cd", "#ffd57c"]

## A linha (caixinha, prêmio, presente, novidade, pedido) aparece nesta aba?
var shown_on_screen: bool = true:
	set(value):
		shown_on_screen = value
		_sync()
## O presente que está na mão entra na linha? Na aba Tiro não: quem o pede ali é o balão dele.
var gifts_here: bool = false:
	set(value):
		_stale = _stale or value != gifts_here
		gifts_here = value
## Os avisos usam a faixa nesta aba?
var notices_here: bool = true:
	set(value):
		notices_here = value
		_sync()

## A dança dos prêmios corre (`MissionDance`): a faixa guarda o que mudou no jogo e só se redesenha no fim.
var dancing: bool = false:
	set(value):
		if value == dancing:
			return
		dancing = value
		if value:
			_air = 0
			_relay.stop()
			if _hand != null:
				_hand.rest()
			return
		_close_road()
		refresh()

var strip: SpeakerStrip
var _line: Dictionary = {"state": "", "key": "", "npc": ""}
var _stale := true  # o jogo mudou enquanto a linha não estava à vista
var _notice: Dictionary = {}
var _voice: Dictionary = {}
var _kind := ""  # o que a faixa mostrou por último: "notice", "voice", "cheer" ou "line"
var voice_row := true:  # a fala continua com a roda de comidas aberta, que recolhe só a linha
	set(value):
		if value == voice_row: return
		voice_row = value
		_sync()
var _row_shown := true  # a linha 2 do HUD está à vista (folha, painel ou bandeja escondem a faixa junto)
var _leaving := false
var _queued := false
var _row_tween: Tween
var _tapped_at := -DOUBLE_TAP_MSEC

var _showing := ""  # o que está à vista agora: "chapter:…", "prizes", "gift:…", "news:…" ou o pedido
var _since := 0     # desde quando (ms)
var _speaking := "" # quem falou por último num pedido: é quem fica na frente dos prêmios
var _star := ""     # vários prêmios: quem está na frente
var _party_key := ""  # prêmios que já fizeram festa à vista
var _party_count := 0
var _relay := Timer.new()
var _news_time := Timer.new()
var _hand: GuideHand
var _hand_on := false
var _hint := ""             # o pedido (ou a novidade) com a mãozinha no Ir agora: a pessoa ficou parada no Mapa
var _hinted: Dictionary = {}  # os que já ganharam essa ajuda
var _road: MissionRoad      # a trilha no lugar da faixa, só enquanto o Tirinho anda
var _air_time := Timer.new()  # se o voo se perder, a conta anda assim mesmo
var _air := 0               # coisas colhidas a caminho de um desenho do pedido: a conta só anda quando chegam
var _left: Dictionary = {}  # quem estava à vista quando a faixa saiu: {npc, art, rect, frame}


func _init() -> void:
	name = "NextStep"
	focus_mode = Control.FOCUS_NONE
	visible = false
	position = POS
	size = Vector2(344.0, HEIGHT)
	for style_name: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	strip = SpeakerStrip.new()
	add_child(strip)
	strip.action_pressed.connect(_on_action)
	strip.height_changed.connect(func(height: float) -> void:
		size.y = height
		pivot_offset = size / 2.0)
	pressed.connect(_on_pressed)
	for timer: Timer in [_relay, _news_time, _air_time]:
		timer.one_shot = true
		add_child(timer)
	_relay.wait_time = RELAY
	_relay.timeout.connect(_on_relay)
	_news_time.wait_time = NEWS_LAST
	_news_time.timeout.connect(func() -> void: GameState.dismiss_news(_showing.trim_prefix("news:")))
	_air_time.timeout.connect(func() -> void:
		_air = 0
		refresh())
	visibility_changed.connect(_on_visibility)


func _ready() -> void:
	Events.state_changed.connect(_on_state_changed)
	for beat: Signal in [Events.home_cheered, Events.home_eased, Events.home_settled]:
		beat.connect(_queue_sync)
	refresh()


func set_width(width: float) -> void:
	size.x = width
	pivot_offset = size / 2.0
	strip.set_width(width)


## O busto sai para cima da faixa: tocar nele também vale.
func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(point) or strip.bust_rect().has_point(point)


## Folha, painel ou cartão: a faixa some junto com a linha 2 do HUD.
func set_row_shown(shown: bool) -> void:
	if shown == _row_shown:
		return
	_row_shown = shown
	if _kind == "voice" and voice_row and not _voice.is_empty():
		_sync()
		return
	if _row_tween:
		_row_tween.kill()
	if Motion.reduced or not is_inside_tree():
		modulate.a = 1.0
		_sync()
		return
	if shown:
		_sync()
		modulate.a = 0.0
		_row_tween = create_tween()
		_row_tween.tween_property(self, "modulate:a", 1.0, Motion.FADE)
	else:
		_row_tween = create_tween()
		_row_tween.tween_property(self, "modulate:a", 0.0, Motion.FADE)
		_row_tween.tween_callback(func() -> void:
			modulate.a = 1.0
			_sync())


# --- O que a faixa mostra ------------------------------------------------------------

## O jogo mudou: uma leitura só por quadro, e nenhuma enquanto a linha não aparece nesta tela.
func _on_state_changed() -> void:
	_stale = true
	_queue_sync()


## Lê a coisa da vez e redesenha se mudou. Só lê: quem muda o jogo é o toque.
func refresh() -> void:
	_stale = true
	_sync()


func _read() -> void:
	var perf := PerfRecorder.begin()
	_stale = false
	_line = QuestBoard.line(gifts_here)
	PerfRecorder.end("next_step.refresh", perf)


## "box", "prize", "gift", "news", "request" ou "" (nada aberto).
func state() -> String:
	return str(_line.state)


func _is_gold() -> bool:
	return state() in ["box", "prize"]


## Um prêmio ou uma novidade acabou de chegar à vista: as lições esperam a pessoa ler e pegar com calma.
func holding() -> bool:
	if dancing:
		return true
	var calm := 0
	if _showing.begins_with("chapter:") or _showing == "prizes":
		calm = PRIZE_CALM
	elif _showing.begins_with("news:"):
		calm = NEWS_CALM
	return Time.get_ticks_msec() - _since < calm


## Aviso na faixa: {text, icon, tone, tint}. Quem controla o tempo é o `Notice`.
func show_notice(data: Dictionary) -> void:
	_notice = notice_content(data)
	_sync()


## O que a faixa mostra para um aviso `{text, icon, tone, tint, look}`; é a mesma conta aqui e na faixa por cima das telas.
static func notice_content(data: Dictionary) -> Dictionary:
	var content := {"key": "notice:" + str(data.text), "item": data.icon, "text": str(data.text), "tone": str(data.get("tone", "")),
		"tint": data.get("tint", TIRO_TINT), "notice": true}
	content.merge(data.get("look", {}), true)
	return content


func clear_notice() -> void:
	if _notice.is_empty():
		return
	_notice = {}
	_queue_sync()


func has_notice() -> bool:
	return not _notice.is_empty()


## A fala de uma lição na faixa, dita por `npc`. Vale em qualquer aba (ordem: aviso > fala > linha) e fica até
## `clear_voice`. Com `button` = "next" aparece "Entendi", e o toque nele emite `voice_next`.
func show_voice(npc: String, text: String, button: String = "") -> void:
	var next := speaker(npc)
	next["text"] = text
	next["btn"] = button
	next["btn_text"] = "Entendi" if button == "next" else ""
	if next == _voice:
		return
	_voice = next
	_queue_sync()


func clear_voice() -> void:
	if _voice.is_empty():
		return
	_voice = {}
	_queue_sync()


func has_voice() -> bool:
	return not _voice.is_empty()


## A fala está mesmo à vista? (folha, painel ou bandeja aberta recolhe a faixa: aí a lição fala perto do alvo)
func voice_fits() -> bool:
	return (_row_shown or voice_row) and _notice.is_empty()


## Onde está o "Ir" do pedido desta missão, para a mãozinha apontar. `Rect2()` quando a faixa mostra outra coisa (fala,
## aviso, prêmio, presente, novidade ou o pedido de outra pessoa) ou o botão não é o Ir.
func go_rect(quest: String) -> Rect2:
	if quest == "" or dancing or _leaving or _kind != "line" or state() != "request" or not is_visible_in_tree() \
			or not _notice.is_empty() or not _voice.is_empty() or str(_line.request.quest) != quest or _button_of(_line.request) != "go":
		return Rect2()
	return strip.button_rect()


## Várias mudanças no mesmo quadro viram uma troca só.
func _queue_sync() -> void:
	if not _queued:
		_queued = true
		_sync.call_deferred()


func _sync() -> void:
	_queued = false
	if strip == null:
		return
	var here := _row_shown and shown_on_screen
	if dancing:
		if not here:
			MissionDance.of(self).cut(self)
			return
		_stale = true
		if _voice.is_empty():
			return
		_close_road()
	if _air > 0:
		if here and _notice.is_empty() and _voice.is_empty():
			_stale = true
			return
		_air = 0
	# No começo, o próximo pedido espera ele terminar de curtir o cuidado; enquanto isso a Laís comenta (`HomePace`).
	var cheer := HomePace.cheer() if here else {}
	if here and _stale and cheer.is_empty() and is_inside_tree():
		_read()
	var kind := ""
	if notices_here and not _notice.is_empty():
		kind = "notice"
	elif (_row_shown or voice_row) and not _voice.is_empty():
		kind = "voice"
	elif not cheer.is_empty():
		kind = "cheer"
	elif here and state() != "":
		kind = "line"
	if kind != "":
		_kind = kind
		_leaving = false
		var content: Dictionary = _notice if kind == "notice" else _voice
		if kind == "cheer":
			content = speaker(str(cheer.npc))
			content.merge({"text": str(cheer.text), "btn": "", "btn_text": ""}, true)
		if kind == "line":
			content = _line_content()
		if not visible:
			strip.arriving(content)  # estava fora da tela: entra já com a frase nova
		visible = true
		strip.staying()
		if kind != "line":
			strip.set_content(content)
		elif not _is_gold():
			_party_key = ""
			_hand_on = false
			strip.set_content(content)
		elif is_visible_in_tree():  # num minijogo de tela cheia a festa espera a faixa voltar
			content["cheer"] = _is_fresh()
			strip.set_content(content)
	elif visible and _row_shown and not _leaving and (_kind != "line" or shown_on_screen):
		# Acabou o aviso ou a fala e não há nada para mostrar aqui: a faixa sai andando.
		_leaving = true
		strip.leave(func() -> void:
			if not _leaving:
				return
			_leaving = false
			_hide())
	elif not _leaving or not _row_shown or (_kind == "line" and not shown_on_screen):
		_leaving = false
		_hide()
	_follow()


func _hide() -> void:
	var art := strip.speaker_art()
	if visible and _kind == "line" and art != null:
		_left = {"npc": strip.speaker(), "art": art, "rect": strip.person_home(art), "frame": Engine.get_process_frames()}
	visible = false
	if state() == "" or _is_gold():
		strip.reset()  # ao voltar, entra de novo


## Voltou à vista (fim de um minijogo) ou saiu dela.
func _on_visibility() -> void:
	if is_visible_in_tree():
		_queue_sync()
	else:
		_follow()


## Quem fala: plaquinha, cor e busto (ou o rosto num disco, para quem ainda não tem busto). O Tiro é a cabeça dele.
static func speaker(npc: String) -> Dictionary:
	if npc == "tiro":
		return {"key": npc, "tag": str(QuestArt.look(npc).tag), "tint": TIRO_TINT, "tiro": true}
	var def: Dictionary = Database.npcs.get(npc, {})
	var look: Dictionary = def.get("strip", {})
	var result := {"key": npc, "tag": str(look.get("tag", def.get("name", "")))}
	if look.has("tint"):
		result["tint"] = look.tint
	var bust := str(look.get("bust", ""))
	if bust != "" and ResourceLoader.exists(bust):
		result["bust"] = load(bust)
	else:
		result["disc"] = ProgressionUi.npc_portrait(npc)
	return result


func _line_content() -> Dictionary:
	match state():
		"box":
			return _gold_content(str(_line.npc), "Fim do capítulo!", QuestArt.box_prize(), "open", "Abrir")
		"prize":
			return _prize_content()
		"gift":
			return {"key": str(_line.key), "tint": TIRO_TINT, "picture": QuestArt.item(str(_line.item)), "text": "É para o Tiro!",
				"btn": "give", "btn_text": "Dar"}
		"news":
			var news: Dictionary = _line.news
			return {"key": str(_line.key), "tint": TIRO_TINT, "picture": news.icon, "text": str(news.text),
				"btn": "go", "btn_text": "Ir"}
		"lesson":
			var said := speaker(str(_line.npc))
			said.merge({"text": str(_line.text), "btn": "go", "btn_text": "Ir"}, true)
			return said
	_speaking = str(_line.npc)
	return _request_content(_line.request)


static func _gold_content(npc: String, text: String, prizes: Array, button: String, caption: String, many: bool = false) -> Dictionary:
	var result := speaker(npc if npc != "" else "tiro")
	result.merge({"gold": true, "many": many, "text": text, "prizes": prizes, "btn": button, "btn_text": caption}, true)
	return result


## Um prêmio, ou a soma de todos com as pessoas se revezando na frente.
func _prize_content() -> Dictionary:
	var list: Array = _line.prizes
	var people := _prize_people()
	if _star not in people:
		_star = _speaking if _speaking in people else people[0]
	var total := GameState.prizes_total()
	var many := list.size() > 1
	var title := "" if many else str(list[0].get("title", ""))
	return _gold_content(_star, "%d prontas!" % list.size() if many else (title if title != "" else "Completou!"),
		QuestArt.prizes(total, int(total.get("bones", 0)), 3 if many else 4), "claim", "Pegar tudo" if many else "Pegar", many)


func _prize_people() -> Array[String]:
	var result: Array[String] = []
	if state() == "prize":
		for entry: Dictionary in _line.prizes:
			var npc := str(entry.npc) if str(entry.npc) != "" else "tiro"
			if npc not in result:
				result.append(npc)
	return result


## Dar (já está na mão), Ir (há um caminho) ou Ver (abre o "Como fazer").
static func _button_of(entry: Dictionary) -> String:
	if bool(entry.give):
		return "give"
	return "help" if QuestBoard.target(entry).is_empty() else "go"


## O passo da vez de um pedido: a frase, os desenhos (um por unidade ou um por passo), o prêmio e o botão.
static func _request_content(entry: Dictionary) -> Dictionary:
	var step: Dictionary = entry.steps[entry.now]
	var need := int(step.need)
	var button := _button_of(entry)
	var result := speaker(str(entry.npc))
	result.merge({"text": str(step.text), "have": int(step.have), "need": need if need > 1 else 0,
		"prizes": QuestArt.prizes(entry.rewards, 1 if bool(entry.bone) else 0, 3),
		"btn": button, "btn_text": {"give": "Dar", "help": "Ver", "go": "Ir"}[button]}, true)
	if need > 1:
		result["pips"] = QuestArt.goal(step.goal)
	elif (entry.steps as Array).size() > 1:
		var pips: Array[Dictionary] = []
		for row: Dictionary in entry.steps:
			pips.append({"icon": QuestArt.goal(row.goal), "done": bool(row.done)})
		result["pips"] = pips
	return result


# --- Enquanto está à vista ------------------------------------------------------------

## Um prêmio que ainda não fez festa à vista? (conta uma vez por chegada)
func _is_fresh() -> bool:
	var count := (_line.prizes as Array).size() if state() == "prize" else 1
	var fresh := str(_line.key) != _party_key or count > _party_count
	_party_key = str(_line.key)
	_party_count = count
	if fresh:
		_offer_hand()
	return fresh


## Acompanha a linha à vista: as pessoas que se revezam, a mãozinha das primeiras vezes e a novidade já vista.
func _follow() -> void:
	var now := ""
	if _kind == "line" and visible and not _leaving and is_visible_in_tree():
		now = str(_line.key)
	if now != _showing:
		var before := _showing
		var seen := Time.get_ticks_msec() - _since
		_showing = now
		_since = Time.get_ticks_msec()
		if _hand != null:
			_hand.rest()  # outra coisa na faixa: a mão espera de novo antes de apontar
		if before.begins_with("news:") and seen >= NEWS_SEEN:
			GameState.dismiss_news.call_deferred(before.trim_prefix("news:"))  # a pessoa já leu e foi fazer outra coisa
		if now.begins_with("news:"):
			_news_time.start()
		else:
			_news_time.stop()
	var gold := now != "" and _is_gold()
	if gold and _prize_people().size() > 1:
		if _relay.is_stopped():
			_relay.start()
	else:
		_relay.stop()
	if gold and _hand_on:
		_point_button(HAND_AFTER)
	elif _hint != "" and _hint == now:
		_point_button(0.0)
	elif _hand != null:
		_hand.rest()


func _point_button(late: float) -> void:
	if _hand == null:
		_hand = GuideHand.new()
		_hand.name = "PrizeHand"
		_hand.z_index = 4
		add_child(_hand)
	# O dedo aponta o canto de baixo do botão, à esquerda: não cobre as letras, nem o Caderninho e os rostos do Mapa,
	# que moram embaixo da ponta direita.
	_hand.tap(func() -> Vector2:
		var rect := strip.button_rect()
		return rect.position + Vector2(-4.0 if _hint == "" else 8.0, rect.size.y * 0.84) - global_position, late)


## A pessoa ficou parada: a mãozinha aponta o Ir até o próximo toque, uma vez por pedido ou novidade.
## false = não há Ir à vista (outro botão, fala, aviso ou nada): quem chama ajuda de outro jeito.
func hint_go() -> bool:
	if not is_visible_in_tree() or _showing == "" or dancing or strip.button_kind() != "go":
		return false
	if not _hinted.has(_showing):
		_hinted[_showing] = true
		_hint = _showing
		_follow()
	return true


func _input(event: InputEvent) -> void:
	if _hint != "" and (event is InputEventScreenTouch or event is InputEventMouseButton) and event.is_pressed():
		_hint = ""
		_follow()


func _on_relay() -> void:
	var people := _prize_people()
	if people.size() < 2 or _showing == "":
		return
	_star = people[(people.find(_star) + 1) % people.size()]
	strip.turn_to(speaker(_star))
	_relay.start()


## Nas três primeiras vezes que um prêmio espera, a mãozinha aponta o botão se ninguém tocar.
func _offer_hand() -> void:
	for turn in range(1, HAND_TIMES + 1):
		var key := "ui:prize_hand:%d" % turn
		if not GameState.progress.seen.has(key):
			_hand_on = true
			GameState.mark_seen.call_deferred([key] as Array[String])
			return


# --- O que você faz enche o pedido ----------------------------------------------------

## Onde fica o próximo desenho por encher do pedido à vista, se é este item que ele quer (`Vector2.INF` = não é).
## Vale no mesmo quadro em que o jogo mudou: a faixa ainda mostra a conta de antes.
func wants(item: String) -> Vector2:
	if dancing or _kind != "line" or state() != "request" or not is_visible_in_tree() or Motion.reduced:
		return Vector2.INF
	var step: Dictionary = _line.request.steps[_line.request.now]
	if QuestArt.goal(step.goal) != QuestArt.item(item):
		return Vector2.INF
	return strip.next_pip(_air)


## Um deles vem voando; `caught` quando chegar. Se não chegar em `limit` segundos, a conta anda assim mesmo.
func expect(limit: float = 1.2) -> void:
	_air += 1
	wait_more(limit)


## O que vem ainda demora (o cesto da horta espera o dedo acabar de colher).
func wait_more(limit: float) -> void:
	if _air > 0:
		_air_time.start(maxf(limit, _air_time.time_left))


## Onde está quem pediu, enquanto espera alguma coisa chegar (`Vector2.INF` = não espera mais nada).
func waiting_at() -> Vector2:
	if _air <= 0 or _kind != "line" or not is_visible_in_tree():
		return Vector2.INF
	return get_global_transform_with_canvas() * strip.bust_rect().get_center()


func caught() -> void:
	if _air <= 0:
		return
	strip.fill_pip()
	var timer := get_tree().create_timer(0.18)
	timer.timeout.connect(func() -> void:
		if _air > 0:
			_air -= 1
			if _air == 0:
				refresh())


# --- A dança ---------------------------------------------------------------------------

## A conversa no mapa abre por cima: a faixa sai já, e quem falava nela pula para o meio (`take_off`).
func hand_over() -> void:
	if _row_tween:
		_row_tween.kill()
	modulate.a = 1.0
	_sync()


## Quem acabou de sair da faixa, para a tela de Missões recebê-lo voando ({} se não era ele, ou se já faz tempo).
func take_off(npc: String) -> Dictionary:
	var fresh := not _left.is_empty() and Engine.get_process_frames() - int(_left.frame) <= 2
	return _left if fresh and str(_left.npc) == npc else {}


## A faixa vira a trilha, no mesmo balão, como estava antes do prêmio.
func show_road(before: Dictionary) -> MissionRoad:
	if _road == null:
		_road = MissionRoad.new()
		_road.name = "StripRoad"
		add_child(_road)
	_road.position.x = (size.x - MissionRoad.SIZE.x) / 2.0
	_road.set_balloon(size.x)
	strip.visible = false
	_road.visible = true
	_road.set_road(int(before.chapter), int(before.have), int(before.need), bool(before.box))
	_road.enter()
	return _road


func fold_road() -> void:
	if _road != null:
		_road.fold()


func _close_road() -> void:
	if strip.visible:  # a trilha pode já ter se apagado sozinha: quem conta é a faixa
		return
	_road.visible = false
	strip.visible = true
	strip.reopen()


# --- Toques ---------------------------------------------------------------------------

func _tap_ok() -> bool:
	if Time.get_ticks_msec() - _tapped_at < DOUBLE_TAP_MSEC:
		return false
	_tapped_at = Time.get_ticks_msec()
	return true


func _on_action(kind: String) -> void:
	if kind == "next":
		voice_next.emit()
		return
	if _kind == "notice" and not _notice.is_empty():  # o "Ver" de um aviso não mexe no pedido
		notice_tapped.emit()
		return
	if dancing:
		MissionDance.of(self).poke()
		return
	if not _tap_ok():
		return
	Haptics.tap()
	match state():
		"box":
			_open_box()
		"prize":
			_take_prizes()
		"gift":
			QuestActions.give_to_tiro(str(_line.item), _button_center())
		"news":
			var news: Dictionary = _line.news
			GameState.dismiss_news(str(news.key))
			Places.go(news.go)
		"lesson":
			Places.go(_line.go)
		"request":
			var entry: Dictionary = _line.request
			if kind == "give":
				QuestActions.deliver(entry, MissionDance.StripStage.new(self))
			else:
				QuestActions.go(entry)


## Tocar no resto da faixa: o aviso faz o que ele faz; o dourado, o presente e a novidade aceitam a faixa inteira;
## o pedido abre a tela de Missões já nele.
func _on_pressed() -> void:
	if dancing:
		MissionDance.of(self).poke()
		return
	if _kind == "notice" and not _notice.is_empty():
		notice_tapped.emit()
		return
	if _kind != "line" or state() == "":
		return  # a fala da lição só espera a pessoa fazer (ou o "Entendi")
	if state() != "request" or not GameState.progress.feature_unlocked("tab_tasks"):
		_on_action(str(_line_content().btn))
		return
	if not _tap_ok():
		return
	var page := get_tree().root.find_child("TasksScreen", true, false)
	if page != null:
		page.call("show_request", str(_line.key))
	Events.screen_requested.emit(&"tasks")


func _button_center() -> Vector2:
	return strip.button_rect().get_center()


## Pega tudo o que espera (nunca a caixinha).
func _take_prizes() -> void:
	MissionDance.of(self).collect(MissionDance.StripStage.new(self), int(GameState.prizes_total().coins), GameState.take_prizes)


## Abre a caixinha do capítulo.
func _open_box() -> void:
	MissionDance.of(self).open_box(MissionDance.StripStage.new(self))
