class_name MissionPage
extends Control
## A aba Missões: uma pessoa, um pedido, um botão. Junta as peças (balão, rostos, trilha) ao quadro de pedidos
## (`QuestBoard`) e ao `GameState`. Os nós nascem uma vez; o conteúdo só troca quando muda. Escondida, não trabalha.
## A escolha da tela é `_sel`: "box", "prize:<id>", "*" (várias prontas), "news:<chave>", a chave de um pedido ou "rest".

const ART := "res://assets/sprites/ui/missions/"
const LOCK_MS := 350     # toque duplo não dispara duas ações
const RELAY := 2.7       # várias prontas: as pessoas se revezam
const ASIDE := 1.9       # frase por um instante
const SWIPE := 44.0
const TAP := 10.0
const TIRO_SIZE := Vector2(512.0, 432.0)
const TIRO_TALL := 0.617  # altura dele no quadro: o bebê e o Dentinhos
const TIRO_TALL_TEEN := 0.671
const TIRO_BASE := 369.5  # das patas até o topo do quadro
const NEWS_H := 212.0
const NEWS_W := 300.0
const SWAY := 4.4
const RAY_TURN := 26.0
const NEWS_SEEN_MS := 1500  # novidade à vista por isso e a aba fechada = vista (como na faixa)
const RISE := 440.0
const HAND_PRIZE := 2.3  # a mãozinha: prêmio esperando, caixinha fechada, e o Ir na primeira vez aqui
const HAND_BOX := 1.1
const HAND_GO := 0.9

## A dança dos prêmios corre (`MissionDance`): a tela guarda o que mudou no jogo, não aceita toque e só se redesenha
## no fim.
var dancing: bool = false:
	set(value):
		if value == dancing:
			return
		dancing = value
		_shield.visible = value
		if value:
			_relay.stop()
			_aside.stop()
			_cancel_drag()
			_hand.rest()
		elif _shown:
			_dance_over()

var _anim := HomeAnim.new()
var _shield := Control.new()  # segura os toques durante a dança
var _hand := GuideHand.new()
var _hand_go := false         # a mãozinha do Ir desta abertura (só na primeira vez que a pessoa vem aqui)
var _folded := false          # balão, pessoa e rostos saíram: voltam no fim da dança
var _flying := false          # quem estava na faixa vem voando para o meio
var _rise := RISE
var _home := TextureRect.new()
var _soft := TextureRect.new()
var _rays := TextureRect.new()
var _tiro: TextureRect
var _animator: PetAnimator
var _clip := Control.new()   # recorte da pessoa: nada aparece abaixo do balão
var _sway_box := Control.new()
var _person := TextureRect.new()
var balloon := MissionBalloon.new()
var shelf := MissionShelf.new()  # os pedidos de quem está no meio
var _shelved := false            # a prateleira está posta: a pessoa senta atrás dela
var _faces := MissionFaces.new()
var road := MissionRoad.new()
var _relay := Timer.new()
var _aside := Timer.new()
var _next_step: Control
var _layout: Dictionary = {}

var _sel := ""
var _want := ""            # pedido pedido de fora com a tela escondida
var _star := ""            # quem está no meio quando há várias prontas
var _at: Dictionary = {}   # pessoa -> último pedido visto
var _steps: Dictionary = {}  # pedido -> passo escolhido
var _piece := 0
var _replay := ""
var _content: Dictionary = {}
var _mid := ""             # "", "news", "tiro" ou a pessoa
var _mid_art: Texture2D
var _sinking := false       # alguém descendo: nada toma o lugar do movimento até o próximo subir
var _npc := ""             # dona do que está no meio
var _lock := 0
var _news_since := 0
var _known_prizes: Array[String] = []
var _known_news: Array[String] = []
var _known_box := ""
var _prefer_story := false
var _seen: Array[String] = []
var _shown := false
var _queued := false
var _clock := 0.0
var _turning := 0.0
var _pet_hidden := -10
var _drag_from := ""       # "", "page" ou "balloon"
var _drag_start := Vector2.ZERO
var _drag_move := ""       # "", "balloon" ou "person"


func _init() -> void:
	name = "MissionPage"
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	add_child(_anim)
	_dress(_home, self, "Home")
	_home.stretch_mode = TextureRect.STRETCH_SCALE
	_home.texture = load(HomeUi.DIR + "home_room.png")
	_dress(_soft, self, "Soft")
	_soft.stretch_mode = TextureRect.STRETCH_SCALE
	_soft.texture = load(ART + "room_soft.png")
	_dress(_rays, self, "Rays")
	_rays.texture = load(ART + "rays.png")
	_rays.size = Vector2(560.0, 560.0)
	_rays.pivot_offset = _rays.size / 2.0
	_rays.visible = false
	_clip.name = "PersonClip"
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip)
	_sway_box.name = "PersonSway"
	_sway_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_sway_box)
	_dress(_person, _sway_box, "Person")
	_person.visible = false
	add_child(shelf)
	shelf.picked.connect(_on_shelf)
	add_child(balloon)
	balloon.action.connect(_on_action)
	balloon.turned.connect(func(direction: int) -> void: _turn(direction))
	balloon.more.connect(_on_more)
	balloon.slot_tapped.connect(_on_slot)
	balloon.prize_tapped.connect(_on_prize)
	balloon.tag_tapped.connect(_on_tag)
	balloon.gui_input.connect(func(event: InputEvent) -> void: _pointer(event, "balloon"))
	add_child(_faces)
	_faces.picked.connect(_on_face)
	add_child(road)
	road.box_tapped.connect(func() -> void:
		if int(GameState.story_road().need) == 0:
			StoryBook.open()  # a história acabou: a caixinha vira o livro dela
		else:
			_select("box"))
	_hand.name = "MissionHand"
	add_child(_hand)
	_shield.name = "DanceShield"
	_shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shield.visible = false
	add_child(_shield)
	for timer: Timer in [_relay, _aside]:
		timer.one_shot = true
		add_child(timer)
	_relay.wait_time = RELAY
	_relay.timeout.connect(_on_relay)
	_aside.wait_time = ASIDE
	_aside.timeout.connect(func() -> void: balloon.phrase(str(_content.get("text", ""))))
	set_process(false)


func _ready() -> void:
	resized.connect(_place)
	resized.connect(_on_visibility)  # nascida à vista e ainda sem tamanho: abre quando ele chegar
	visibility_changed.connect(_on_visibility)
	Events.state_changed.connect(_queue)
	var pet := get_tree().root.find_child("PetScreen", true, false) as CanvasItem
	if pet != null:
		pet.visibility_changed.connect(func() -> void:
			if not pet.visible: _pet_hidden = Engine.get_process_frames())
	_place()
	_on_visibility()


# --- Quem vem de fora --------------------------------------------------------------------------------------

## Mostra um pedido: a chave do `QuestBoard` ("quest:<id>", "today", "weekly:<id>"...) ou "prizes" (os prêmios).
func show_request(key: String) -> void:
	if not _shown or dancing:
		_want = key
		return
	var wanted := _wanted(key, _read())
	if wanted != "":
		_select(wanted)


## Mostra o pedido da frente de uma pessoa.
func show_person(npc: String) -> void:
	var key := _front(npc, _read())
	if key != "":
		show_request(key)


## O que um pedido de fora quer dizer na tela; "" = já não existe.
func _wanted(key: String, data: Dictionary) -> String:
	if key == "prizes" or key == "*" or key.begins_with("prize:"):
		return _prize_key(data)
	if key == "box":
		return "" if (data.box as Dictionary).is_empty() else key
	if key.begins_with("news:"):
		return key if "news:" + str((data.news as Dictionary).get("key", "")) == key else ""
	return "" if _find(data.requests, key).is_empty() else key


# --- Abrir e fechar ----------------------------------------------------------------------------------------

func _on_visibility() -> void:
	var now := is_visible_in_tree() and size.x > 0.0 and size.y > 0.0
	if now == _shown:
		return
	_shown = now
	if now:
		_open()
	else:
		_close()


func _open() -> void:
	get_viewport().snap_2d_transforms_to_pixel = false
	_place()
	_watch_next_step()
	_content = {}
	balloon.visible = false
	balloon.position = _layout.balloon
	_mid = ""
	_mid_art = null
	_person.visible = false
	_folded = false
	_hide_tiro()
	var data := _read()
	var wanted := _wanted(_want, data) if _want != "" else ""
	_want = ""
	_sel = _first_choice(data)
	if wanted != "":
		_sel = wanted
	_piece = 0
	_replay = ""
	_remember(data)
	_apply(data, "enter")
	if Engine.get_process_frames() - _pet_hidden <= 1:
		_anim.run(&"soft", 350, func(p: float) -> void: _soft.modulate.a = p, HomeAnim.EASE)
	else:
		_soft.modulate.a = 1.0
	_faces.enter(190.0)
	road.enter()
	_wake()


## A tela sumiu: tudo que estava no meio do caminho morre; reabrir monta o estado de novo.
func _close() -> void:
	MissionDance.of(self).cut(self)
	dancing = false
	_stop_flying()
	_hand.rest()
	for key: StringName in [&"soft", &"person", &"tiro", &"rays"]:
		_anim.stop(key)
	_relay.stop()
	_aside.stop()
	_cancel_drag()
	if _animator != null:
		_animator.process_mode = Node.PROCESS_MODE_DISABLED
		_animator.drop_hidden_clips()
	set_process(false)
	if _sel.begins_with("news:") and Time.get_ticks_msec() - _news_since >= NEWS_SEEN_MS:
		GameState.dismiss_news(_sel.trim_prefix("news:"))
	if not _seen.is_empty():
		var keys: Array[String] = _seen.duplicate()
		_seen.clear()
		GameState.mark_seen(keys)


func _watch_next_step() -> void:
	if _next_step != null and is_instance_valid(_next_step):
		return
	_next_step = get_tree().root.find_child("NextStep", true, false) as Control
	if _next_step != null:
		_next_step.visibility_changed.connect(_sync_road)


## A faixa do HUD falando (uma lição) toma o lugar da trilha: nunca as duas.
func _sync_road() -> void:
	road.visible = _next_step == null or not is_instance_valid(_next_step) or not _next_step.is_visible_in_tree()


func _queue() -> void:
	if _shown and not _queued:
		_queued = true
		_flush.call_deferred()


func _flush() -> void:
	_queued = false
	if _shown and not dancing:
		_refresh()


# --- O que há para mostrar ----------------------------------------------------------------------------------

## Uma leitura só por vez: {requests, prizes, box, news}.
func _read() -> Dictionary:
	return {"requests": QuestBoard.requests(), "prizes": GameState.prizes_waiting(), "box": GameState.chapter_box(),
		"news": QuestBoard.news()}


func _remember(data: Dictionary) -> void:
	_known_prizes.assign((data.prizes as Array).map(func(entry: Dictionary) -> String: return str(entry.id)))
	_known_news.assign(GameState.news)
	_known_box = str((data.box as Dictionary).get("id", ""))


static func _owner(entry: Dictionary) -> String:
	var npc := str(entry.get("npc", ""))
	return npc if npc != "" else "tiro"


static func _find(list: Array, key: String) -> Dictionary:
	for entry: Dictionary in list:
		if str(entry.key) == key:
			return entry
	return {}


static func _place_of(npc: String) -> int:
	var at := QuestBoard.PEOPLE.find(npc)
	return at if at >= 0 else QuestBoard.PEOPLE.size() - 2


func _prize_key(data: Dictionary) -> String:
	var prizes: Array = data.prizes
	if prizes.is_empty():
		return ""
	return "*" if prizes.size() > 1 else "prize:" + str(prizes[0].id)


## Caixinha, prêmios, novidade.
func _urgent(data: Dictionary) -> String:
	if not (data.box as Dictionary).is_empty():
		return "box"
	if not (data.prizes as Array).is_empty():
		return _prize_key(data)
	if not (data.news as Dictionary).is_empty():
		return "news:" + str(data.news.key)
	return ""


func _first_choice(data: Dictionary) -> String:
	_star = ""
	var urgent := _urgent(data)
	return urgent if urgent != "" else str(QuestBoard.current().get("key", "rest"))


## Prêmios e pedidos de uma pessoa, na ordem das setas.
func _cards(npc: String, data: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for entry: Dictionary in data.prizes:
		if _owner(entry) == npc:
			result.append("prize:" + str(entry.id))
	for entry: Dictionary in data.requests:
		if entry.npc == npc:
			result.append(str(entry.key))
	return result


## O pedido da frente de uma pessoa: o escolhido; o que tem prêmio; o que dá para entregar; o último visto; o primeiro.
func _front(npc: String, data: Dictionary) -> String:
	var cards := _cards(npc, data)
	if cards.is_empty():
		return ""
	if _sel in cards or cards[0].begins_with("prize:"):
		return _sel if _sel in cards else cards[0]
	for entry: Dictionary in data.requests:
		if entry.npc == npc and entry.give:
			return str(entry.key)
	var last := str(_at.get(npc, ""))
	return last if last in cards else cards[0]


func _valid(data: Dictionary) -> bool:
	if _sel == "box":
		return not (data.box as Dictionary).is_empty()
	if _sel == "*":
		return (data.prizes as Array).size() > 1
	if _sel.begins_with("prize:"):
		return (data.prizes as Array).any(func(entry: Dictionary) -> bool: return "prize:" + str(entry.id) == _sel)
	if _sel.begins_with("news:"):
		return "news:" + str((data.news as Dictionary).get("key", "")) == _sel
	if _sel == "rest":
		return (data.requests as Array).is_empty() and _urgent(data) == ""
	return not _find(data.requests, _sel).is_empty()


## O que passa na frente quando o jogo muda com a tela aberta.
func _resolve(data: Dictionary) -> void:
	var box := str((data.box as Dictionary).get("id", ""))
	var prizes: Array = data.prizes
	var new_prize := prizes.any(func(entry: Dictionary) -> bool: return not str(entry.id) in _known_prizes)
	var new_news := GameState.news.any(func(key: String) -> bool: return not key in _known_news)
	if box != "" and (box != _known_box or new_prize):
		_sel = "box"
	elif new_prize:
		_sel = _prize_key(data)
	elif new_news and not (data.news as Dictionary).is_empty() and prizes.is_empty() and box == "":
		_sel = "news:" + str(data.news.key)
	elif (_sel.begins_with("prize:") and prizes.size() > 1 and _valid(data)) or (_sel == "*" and prizes.size() == 1):
		_sel = _prize_key(data)
	elif not _valid(data):
		_sel = _fallback(data)
	_prefer_story = false
	_remember(data)


## O que sumiu dá lugar ao urgente; depois à história (se fechou um passo) ou à mesma pessoa.
func _fallback(data: Dictionary) -> String:
	var urgent := _urgent(data)
	if urgent != "":
		return urgent
	var story := ""
	for entry: Dictionary in data.requests:
		if entry.kind == "story":
			story = str(entry.key)
	if _prefer_story and story != "":
		return story
	if not _cards(_npc, data).is_empty():
		return _front(_npc, data)
	return story if story != "" else str(QuestBoard.current().get("key", "rest"))


func _forget_talk() -> void:
	_piece = 0
	_replay = ""
	_aside.stop()


## A escolha da pessoa (rosto, seta, arrasto, caixinha). Um prêmio com outros esperando vira "todas".
func _select(key: String, mode: String = "") -> void:
	if not _shown or dancing:
		_want = key
		return
	var data := _read()
	if key == "" or (key == "box" and (data.box as Dictionary).is_empty()):
		return
	if key.begins_with("prize:") and (data.prizes as Array).size() > 1:
		for entry: Dictionary in data.prizes:
			if "prize:" + str(entry.id) == key:
				_star = _owner(entry)
		key = "*"
	if key != _sel:
		_forget_talk()
	_sel = key
	_remember(data)
	_apply(data, mode)


func _refresh() -> void:
	var data := _read()
	var before := _sel
	_resolve(data)
	if before != _sel:
		_forget_talk()
	_apply(data)


# --- Montar o que está no meio -------------------------------------------------------------------------------

## Põe na tela o que `_sel` diz. `mode`: "" (troca), "enter" (abrindo) ou "deal:±1".
func _apply(data: Dictionary, mode: String = "") -> void:
	var view := _view(data)
	var mid := str(view.mid)
	var art: Texture2D = view.art
	var same := mid == _mid and art == _mid_art
	var changed := str(view.content.key) != str(_content.get("key", ""))
	if changed and str(view.content.key).begins_with("news:"):
		_news_since = Time.get_ticks_msec()
	_npc = str(view.npc)
	_set_faces(data)
	var walked := GameState.story_road()
	var complete := int(walked.need) == 0
	road.set_road(0 if complete else int(walked.chapter), int(walked.have), int(walked.need), bool(walked.box))
	_sync_road()
	_set_shelf(data, mid)
	_set_mid(mid, art, mode == "enter")
	# Quem vem voando da faixa chega primeiro: o balão sobe vazio e fala depois.
	_set_balloon(view.content, "enter:150" if mode == "enter" and _flying else mode)
	if same and changed and not mode.begins_with("deal") and _person.visible and not _anim.busy(&"person"):
		_hop()
	_set_rays(bool(view.content.get("gold", false)))
	if _sel == "*" and _prize_people(data).size() > 1:
		if _relay.is_stopped():
			_relay.start()
	else:
		_relay.stop()
	_point()
	_wake()


## A mãozinha, uma só: o prêmio e a caixinha que esperam, e o Ir na primeira vez aqui. Com uma lição na tela, nada.
func _point() -> void:
	var kind := str(_content.get("btn", ""))
	var late := 0.0
	if _sel == "box":
		late = HAND_BOX
	elif bool(_content.get("gold", false)):
		late = HAND_PRIZE
	elif kind == "go" and not _sel.begins_with("news:"):
		if not GameState.progress.seen.has("ui:missions_hand"):
			_hand_go = true
			GameState.mark_seen.call_deferred(["ui:missions_hand"] as Array[String])
		late = HAND_GO if _hand_go else 0.0
	var step := _next_step as NextStep
	if late <= 0.0 or (step != null and step.has_voice()):
		_hand.rest()
		return
	# O dedo aponta a parte de baixo do botão, para não cobrir as letras.
	_hand.tap(func() -> Vector2:
		var rect := balloon.rect_of("BalloonGo")
		return rect.position + rect.size * Vector2(0.5, 0.8) - global_position, late)


## {npc (dona), mid (quem aparece), art, content (o balão)}
func _view(data: Dictionary) -> Dictionary:
	if _sel == "box":
		var npc := _owner(data.box)
		# O que a caixinha dá é surpresa: só o desenho dela.
		return _person_view(npc, _content_of("box", npc, "Fim do capítulo!", {"gold": true,
			"prizes": QuestArt.box_prize(), "btn": "open", "btn_text": "Abrir"}))
	if _sel == "*" or _sel.begins_with("prize:"):
		return _prize_view(data)
	if _sel.begins_with("news:"):
		var news: Dictionary = data.news
		return {"npc": "", "mid": "news", "art": news.icon, "content": _content_of(_sel, "", str(news.text),
			{"name": "Novo!", "btn": "go", "btn_text": "Ir"})}
	var entry := _find(data.requests, _sel)
	if not entry.is_empty():
		return _request_view(entry)
	_sel = "rest"
	return {"npc": "tiro", "mid": "tiro", "art": null, "content": _content_of("rest", "tiro", "Tudo feito por hoje!",
		{"btn": "play", "btn_text": "Brincar"})}


static func _person_view(npc: String, content: Dictionary) -> Dictionary:
	if npc == "tiro":
		return {"npc": npc, "mid": "tiro", "art": null, "content": content}
	return {"npc": npc, "mid": npc, "art": QuestArt.person(npc), "content": content}


static func _content_of(key: String, npc: String, text: String, extra: Dictionary = {}) -> Dictionary:
	var result := {"key": key, "name": "" if npc == "" else str(QuestArt.look(npc).tag), "index": 1, "total": 1,
		"text": text, "chat": false, "slots": [], "now": 0, "icon": null, "have": 0, "need": 0, "prizes": [],
		"gold": false, "btn": "", "btn_text": "", "clock": 0}
	result.merge(extra, true)
	return result


func _prize_people(data: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for entry: Dictionary in data.prizes:
		if not _owner(entry) in result:
			result.append(_owner(entry))
	result.sort_custom(func(a: String, b: String) -> bool: return _place_of(a) < _place_of(b))
	return result


func _prize_view(data: Dictionary) -> Dictionary:
	var prizes: Array = data.prizes
	if _sel == "*":
		var people := _prize_people(data)
		if not _star in people:
			_star = _npc if _npc in people else _owner(prizes[0])
		var total := GameState.prizes_total(prizes.map(func(entry: Dictionary) -> String: return str(entry.id)))
		return _person_view(_star, _content_of("*", _star, "%d prontas!" % prizes.size(), {"gold": true,
			"prizes": QuestArt.prizes(total, int(total.bones)), "btn": "claim", "btn_text": "Pegar tudo"}))
	var entry: Dictionary = prizes[0]
	for other: Dictionary in prizes:
		if "prize:" + str(other.id) == _sel:
			entry = other
	var npc := _owner(entry)
	var title := str(entry.get("title", ""))
	return _person_view(npc, _content_of(_sel, npc, title if title != "" else "Completou!", {"gold": true,
		"prizes": QuestArt.prizes(entry.rewards, 1 if bool(entry.bone) else 0), "btn": "claim", "btn_text": "Pegar"}))


## O passo mostrado: o escolhido (se ainda falta), senão o da vez.
func _step_of(entry: Dictionary) -> int:
	var at := int(_steps.get(entry.key, -1))
	if at >= 0 and at < entry.steps.size() and not bool(entry.steps[at].done):
		return at
	return int(entry.now)


## A aba mostra logo o que fazer; a fala comprida vem só tocando na pessoa.
func _talking(entry: Dictionary) -> bool:
	return str(entry.talk) != "" and _replay == str(entry.key)


func _request_view(entry: Dictionary) -> Dictionary:
	var npc := str(entry.npc)
	var key := str(entry.key)
	_at[npc] = key
	if str(entry.quest) != "" and not "quest:" + str(entry.quest) in _seen:
		_seen.append("quest:" + str(entry.quest))
	var extra := {"clock": 1 if int(entry.clock) > 0 else 0}
	if _talking(entry):
		var pieces := QuestBoard.talk(str(entry.talk))
		_piece = clampi(_piece, 0, pieces.size() - 1)
		extra["chat"] = true
		return _person_view(npc, _content_of(key, npc, pieces[_piece], extra))
	var at := _step_of(entry)
	var step: Dictionary = entry.steps[at]
	var slots: Array[Dictionary] = []
	if entry.steps.size() > 1:
		for row: Dictionary in entry.steps:
			slots.append({"icon": QuestArt.goal(row.goal), "have": row.have, "need": row.need, "done": row.done, "text": row.text})
	var give := bool(entry.give) and at == int(entry.now)
	var caption := "Dar"
	if not give:
		caption = "Ir" if not QuestBoard.target(entry, at).is_empty() else "Ver"
	extra.merge({"slots": slots, "now": at, "icon": QuestArt.goal(step.goal), "have": step.have, "need": step.need,
		"prizes": QuestArt.prizes(entry.rewards, 1 if bool(entry.bone) else 0), "btn": "give" if give else "go",
		"btn_text": caption}, true)
	return _person_view(npc, _content_of(key, npc, str(step.text), extra))


## A fileira: quem tem pedido ou prêmio, com o nível do pedido da frente.
func _set_faces(data: Dictionary) -> void:
	var people: Array[String] = []
	for entry: Dictionary in data.requests:
		if not str(entry.npc) in people:
			people.append(str(entry.npc))
	for npc: String in _prize_people(data):
		if not npc in people:
			people.append(npc)
	people.sort_custom(func(a: String, b: String) -> bool: return _place_of(a) < _place_of(b))
	var list: Array[Dictionary] = []
	var ready: Dictionary = {}
	for npc: String in people:
		var cards := _cards(npc, data)
		var entry := _find(data.requests, _front(npc, data))
		var level := 1.0
		var icon: Texture2D = null
		var clock := 0
		if not entry.is_empty():
			var now: Dictionary = entry.steps[_step_of(entry)]
			level = _level_of(entry)
			icon = QuestArt.icon("today") if entry.kind == "today" else QuestArt.goal(now.goal)
			clock = 1 if int(entry.clock) > 0 else 0
		ready[npc] = cards[0].begins_with("prize:") \
			or (data.requests as Array).any(func(other: Dictionary) -> bool: return other.npc == npc and other.give)
		list.append({"npc": npc, "level": level, "icon": icon, "ready": ready[npc], "count": cards.size(), "clock": clock})
	_faces.set_people(list)
	var selected := "" if _sel.begins_with("news:") or _sel == "rest" else _npc
	_faces.select(selected)
	# Com várias prontas nenhum rosto pulsa (o balão já chama).
	for npc: String in people:
		var tile := _faces.tile(npc)
		var hot := bool(ready[npc]) and _sel != "*" and npc != selected
		if tile.hot != hot:
			tile.set_hot(hot)


## A prateleira só com dois pedidos ou mais; ela diz quantos são, então o balão fica sem setas e sem o "1/5".
func _shelf_keys(data: Dictionary) -> Array[String]:
	var cards := _cards(_npc, data)
	return cards if cards.size() > 1 and _sel in cards else [] as Array[String]


func _set_shelf(data: Dictionary, mid: String) -> void:
	var list: Array[Dictionary] = []
	for key: String in _shelf_keys(data):
		if key.begins_with("prize:"):
			list.append({"key": key, "icon": QuestArt.icon("coin"), "level": 1.0, "ready": true, "story": false})
			continue
		var entry := _find(data.requests, key)
		list.append({"key": key, "icon": QuestArt.icon("today") if entry.kind == "today" else QuestArt.goal(entry.steps[_step_of(entry)].goal),
			"level": _level_of(entry), "ready": bool(entry.give), "story": entry.kind == "story"})
	shelf.set_requests(list, _sel)
	balloon.show_tail(list.is_empty())  # com a prateleira, quem diz de onde vem a fala é o cartão aceso
	var on := not list.is_empty()
	if on == _shelved:
		return
	_shelved = on
	# Outra pessoa vindo: quem sai desce de onde está, e o lugar novo vale para quem chega.
	if mid == _mid and _person.visible:
		_anim.stop(&"person")
		_put_person()


func _level_of(entry: Dictionary) -> float:
	var done := 0
	for row: Dictionary in entry.steps:
		done += int(bool(row.done))
	var now: Dictionary = entry.steps[_step_of(entry)]
	var part := 0.0 if bool(now.done) else float(now.have) / float(now.need)
	return (done + part) / float(entry.steps.size())


## Tocar num cartão da prateleira: aquele pedido entra no balão, vindo do lado dele.
func _on_shelf(key: String) -> void:
	if key == _sel:
		if bool(_content.get("chat", false)):
			_on_more()
		return
	var cards := _cards(_npc, _read())
	_select(key, "deal:%d" % (1 if cards.find(key) > cards.find(_sel) else -1))


# --- O meio: pessoa, novidade ou Tiro -------------------------------------------------------------------------

## Um desce, o outro sobe: nunca dois juntos. Uma troca no meio do caminho substitui a anterior.
func _set_mid(who: String, art: Texture2D, entering: bool) -> void:
	if who == _mid and art == _mid_art:
		return
	_stop_flying()
	var old := _mid
	_mid = who
	_mid_art = art
	if old == "tiro" and who != "tiro":
		_leave_tiro()
	if who == "tiro":
		if _person.visible and not entering:
			_sink(func() -> void:
				_sinking = false
				_person.visible = false)
		else:
			_anim.stop(&"person")
			_sinking = false
			_person.visible = false
		_show_tiro()
	elif _person.visible and not entering:
		_sink(_arrive_person)
	elif not entering or not _fly_in():
		_arrive_person(150.0 if old == "tiro" else 0.0)


## Quem estava falando na faixa pula de lá para o meio, em vez de subir de baixo.
func _fly_in() -> bool:
	_put_person()
	if not MissionDance.of(self).arrive(_mid, person_rect(), _on_landed):
		return false
	_flying = true
	_person.visible = false
	return true


func _on_landed() -> void:
	if not _flying:
		return
	_flying = false
	_person.visible = true
	_wake()


func _stop_flying() -> void:
	if _flying:
		MissionFx.of(self).clear()
		_on_landed()


func _sink(done: Callable) -> void:
	_sinking = true
	var from := _person.position.y
	var to: float = (_person.get_meta("home", _person.position) as Vector2).y + _person.size.y * 1.05
	_anim.run(&"person", 170, func(p: float) -> void:
		_person.position.y = lerpf(from, to, p), HomeAnim.EASE_IN, 0.0, done)


func _arrive_person(delay: float = 0.0) -> void:
	_put_person()
	if not _person.visible:
		return
	var home: Vector2 = _person.get_meta("home")
	var height := _person.size.y
	_anim.run(&"person", 480.0 if _mid == "news" else _rise, func(p: float) -> void:
		var at := [0.0, 0.6, 0.82, 1.0]
		_person.position.y = home.y + height * float(HomeAnim.keys(at, [1.05, -0.06, 0.01, 0.0], p))
		_person.rotation_degrees = float(HomeAnim.keys(at, [0.0, -3.0, 2.0, 0.0], p)), HomeAnim.EASE_OUT, delay)


## Põe a textura de quem está no meio, já no lugar final.
func _put_person() -> void:
	_sinking = false
	_sit()
	var texture := _mid_art
	_person.visible = texture != null and _mid != "tiro"
	if not _person.visible:
		return
	_person.texture = texture
	_person.texture_filter = UiKit.filter_for(texture)
	var rect := _seat(_mid, texture)
	_person.size = rect.size
	_person.position = rect.position
	_person.pivot_offset = Vector2(rect.size.x / 2.0, rect.size.y)
	_person.rotation = 0.0
	_person.scale = Vector2.ONE
	_person.set_meta("home", rect.position)


## O lugar parado de alguém (ou do desenho da novidade), dentro do recorte.
func _seat(who: String, texture: Texture2D) -> Rect2:
	var hp: float = _layout.hp
	var native := texture.get_size()
	if who == "news":
		var shown := native * minf(NEWS_H / native.y, NEWS_W / native.x)
		# A base fica 14 px abaixo do topo do balão.
		return Rect2(Vector2(180.0 - shown.x / 2.0, MissionLayout.OVERHANG + hp - 16.0 - shown.y), shown)
	var width := hp * native.x / native.y
	return Rect2(Vector2(180.0 - width / 2.0 + float(QuestArt.look(who).dx), MissionLayout.OVERHANG), Vector2(width, hp))


## Movimentos da pessoa no lugar: quadros-chave de y, giro e escala (os do protótipo).
func _act(ms: float, at: Array, lift: Array, turn: Array, stretch: Array) -> void:
	if _sinking:
		return
	var home: Vector2 = _person.get_meta("home", _person.position)
	_anim.run(&"person", ms, func(p: float) -> void:
		_person.position.y = home.y + float(HomeAnim.keys(at, lift, p))
		_person.rotation_degrees = float(HomeAnim.keys(at, turn, p))
		_person.scale = HomeAnim.keys(at, stretch, p))


## Mesma pessoa, outro pedido: um pulinho.
func _hop() -> void:
	_act(300, [0.0, 0.4, 0.75, 1.0], [0.0, -5.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0],
		[Vector2.ONE, Vector2(1.02, 1.03), Vector2(1.02, 0.98), Vector2.ONE])


## Alegria (tocar em quem está esperando o Pegar).
func _joy(ms: float = 560.0) -> void:
	_act(ms, [0.0, 0.28, 0.54, 0.78, 1.0], [0.0, -15.0, 0.0, -7.0, 0.0], [0.0, -4.0, 0.0, 3.0, 0.0],
		[Vector2.ONE, Vector2.ONE, Vector2(1.04, 0.95), Vector2.ONE, Vector2.ONE])


func _wave() -> void:
	_act(420, [0.0, 0.35, 0.75, 1.0], [0.0, -12.0, 0.0, 0.0], [0.0, -2.0, 0.0, 0.0],
		[Vector2.ONE, Vector2.ONE, Vector2(1.02, 0.97), Vector2.ONE])


## O Tiro da home, só quando vai para o meio pela primeira vez. Não toma o lugar de `PetAnimator.home`.
func _make_tiro() -> void:
	_tiro = TextureRect.new()
	_dress(_tiro, self, "Tiro")
	_tiro.size = TIRO_SIZE
	move_child(_tiro, _clip.get_index())
	_animator = PetAnimator.new()
	_animator.allow_illustrated_puppy = true
	add_child(_animator)
	_animator.setup(_tiro)


## Ele inteiro entre a trilha e a prateleira: se não couber, o desenho todo fica menor, com as patas no mesmo lugar.
func _tiro_at() -> Vector2:
	var tall := TIRO_SIZE.y * (TIRO_TALL_TEEN if not DogArt.home_clips().is_empty() else TIRO_TALL)
	var fit := minf(1.0, (float(_layout.tiro_feet) - (_layout.road as Rect2).end.y - 4.0) / tall)
	_tiro.size = TIRO_SIZE * fit
	return Vector2(float(_layout.x0) + 180.0 - TIRO_SIZE.x * fit / 2.0, float(_layout.tiro_feet) - TIRO_BASE * fit)


func _show_tiro() -> void:
	_sit()
	if _tiro == null:
		_make_tiro()
	_tiro.visible = true
	_animator.process_mode = Node.PROCESS_MODE_INHERIT
	_anim.run(&"tiro", 200, func(p: float) -> void:
		_tiro.position = _tiro_at() + Vector2(0.0, 26.0 * (1.0 - p))
		_tiro.modulate.a = p, HomeAnim.EASE)


func _leave_tiro() -> void:
	if _tiro == null:
		return
	_anim.run(&"tiro", 200, func(p: float) -> void:
		_tiro.position = _tiro_at() + Vector2(0.0, 26.0 * p)
		_tiro.modulate.a = 1.0 - p, HomeAnim.EASE, 0.0, _hide_tiro)


func _hide_tiro() -> void:
	if _tiro != null:
		_tiro.visible = false
		_animator.process_mode = Node.PROCESS_MODE_DISABLED


# --- Balão, raios e revezamento -----------------------------------------------------------------------------

func _set_balloon(content: Dictionary, mode: String) -> void:
	if content == _content and not mode.begins_with("enter"):
		return
	if str(content.key) != str(_content.get("key", "")) or str(content.btn) != str(_content.get("btn", "")):
		_lock = Time.get_ticks_msec() + LOCK_MS
	_aside.stop()
	var renamed := content.duplicate()
	renamed["name"] = _content.get("name", "")
	# Só o nome mudou (revezamento): o balão fica.
	if str(content.key) == "*" and renamed == _content:
		balloon.rename(str(content.name))
	else:
		balloon.set_content(content, mode)
	_content = content


func _set_rays(gold: bool) -> void:
	if not gold:
		_anim.stop(&"rays")
		_rays.visible = false
	elif not _rays.visible:
		_rays.visible = true
		_anim.run(&"rays", 450, func(p: float) -> void: _rays.modulate.a = 0.9 * p, HomeAnim.EASE)


func _on_relay() -> void:
	if not _shown or _sel != "*":
		return
	if _drag_move != "":
		_relay.start()
		return
	var data := _read()
	var people := _prize_people(data)
	if people.size() < 2:
		return
	_star = people[(people.find(_npc) + 1) % people.size()]
	_apply(data)


# --- Toques -------------------------------------------------------------------------------------------------

func _on_action(kind: String) -> void:
	if Time.get_ticks_msec() < _lock:
		return
	match kind:
		"go": _go()
		"give": _give()
		"claim": _claim()
		"open": _open_box()
		"play": Events.screen_requested.emit(&"pet")


func _go() -> void:
	if _sel.begins_with("news:"):
		var news := QuestBoard.news()
		GameState.dismiss_news(_sel.trim_prefix("news:"))
		var to: Dictionary = news.get("go", {})
		if not to.is_empty():
			_leave_to(Places.go.bind(to))
		return
	var entry := QuestBoard.request(_sel)
	if entry.is_empty():
		return
	var step := _step_of(entry)
	# Sem um lugar só ("Ver") é só o "Como fazer" por cima: a pessoa fica.
	if QuestBoard.target(entry, step).is_empty():
		QuestActions.go(entry, step)
	else:
		QuestBoard.follow(str(entry.key))
		_leave_to(QuestActions.go.bind(entry, step))


## Sair daqui para onde o pedido leva: quem pediu voa até a faixa e o lugar se abre por trás.
func _leave_to(leave: Callable) -> void:
	MissionDance.of(self).go(self, leave)


func _give() -> void:
	var entry := QuestBoard.request(_sel)
	if entry.is_empty():
		return
	_prefer_story = bool(entry.bone)
	QuestActions.deliver(entry, MissionDance.PageStage.new(self))


func _claim() -> void:
	var ids: Array[String] = []
	if _sel == "*":
		for entry: Dictionary in _read().prizes:
			ids.append(str(entry.id))
	elif _sel.begins_with("prize:"):
		ids.append(_sel.trim_prefix("prize:"))
	_collect(ids)


## Pegar os prêmios à vista (nunca a caixinha).
func _collect(ids: Array[String]) -> void:
	var coins := 0
	for entry: Dictionary in GameState.prizes_waiting():
		if str(entry.id) in ids:
			coins += int((entry.rewards as Dictionary).get("coins", 0))
			_prefer_story = _prefer_story or bool(entry.bone)
	if not ids.is_empty():
		MissionDance.of(self).collect(MissionDance.PageStage.new(self), coins, GameState.take_prizes.bind(ids))


func _open_box() -> void:
	MissionDance.of(self).open_box(MissionDance.PageStage.new(self))


## A seta da conversa. No último pedaço, a fala fica vista.
func _on_more() -> void:
	var entry := QuestBoard.request(_sel)
	if entry.is_empty() or not _talking(entry):
		return
	if _piece + 1 < QuestBoard.talk(str(entry.talk)).size():
		_piece += 1
		_refresh()
		return
	_replay = ""
	_piece = 0
	if GameState.progress.seen.has("talk:" + _sel):
		_refresh()
	else:
		GameState.mark_seen(["talk:" + _sel] as Array[String])


## Tocar num selo: o passo por fazer troca a frase e o destino do Ir; o feito só salta.
func _on_slot(index: int) -> void:
	var entry := QuestBoard.request(_sel)
	if entry.is_empty() or index >= entry.steps.size():
		return
	var slot := balloon.find_child("Slot_%d" % index, true, false) as Control
	_bump(slot)
	if bool(entry.steps[index].done) or index == _step_of(entry):
		return
	_steps[_sel] = index
	balloon.phrase(str(entry.steps[index].text))
	_refresh()


func _bump(node: Control) -> void:
	if node == null:
		return
	_anim.run(node, 300, func(p: float) -> void:
		node.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.35, 0.7, 1.0], [1.0, 1.22, 0.95, 1.0], p)))


## Uma frase por um instante.
func _say(text: String) -> void:
	if text == "" or bool(_content.get("chat", false)):
		return
	balloon.phrase(text)
	_aside.start()


func _on_prize() -> void:
	_bump(balloon.find_child("BalloonPrize", true, false) as Control)
	_say(QuestArt.prize_words(_content.get("prizes", [])))


## O reloginho da etiqueta.
func _on_tag() -> void:
	var left := int(QuestBoard.request(_sel).get("clock", 0))
	if left <= 0:
		return
	var time := "%d min" % maxi(1, left / 60)
	if left >= 172800:
		time = "%d dias" % (left / 86400)
	elif left >= 3600:
		time = "%d h" % (left / 3600)
	_say("Vale por mais " + time)


## Tocar na pessoa (ou no Tiro).
func _hello() -> void:
	if _mid == "tiro":
		MissionFx.of(self).hearts(4, global_position + Vector2(float(_layout.x0) + 180.0, float(_layout.tiro_feet) - 170.0))
		return
	if bool(_content.get("chat", false)):
		_on_more()
		return
	if not _person.visible or _mid == "news":
		return
	if bool(_content.get("gold", false)):
		_joy()
		return
	_wave()
	var entry := QuestBoard.request(_sel)
	if not entry.is_empty() and str(entry.talk) != "":
		_replay = _sel
		_piece = 0
		_refresh()


func _on_face(npc: String) -> void:
	var data := _read()
	if _sel.begins_with("news:"):
		# Fazer outra coisa dispensa a novidade.
		var key := _sel.trim_prefix("news:")
		_select(_front(npc, data))
		GameState.dismiss_news(key)
		return
	if _sel == "*":
		if not npc in _prize_people(data):
			_select(_front(npc, data))
		elif npc != _npc:
			_star = npc
			_relay.stop()
			_apply(data)
		else:
			for entry: Dictionary in data.requests:
				if entry.npc == npc:
					_select(str(entry.key))
					return
			_hello()
		return
	var cards := _cards(npc, data)
	if npc == _npc and _sel in cards:
		if bool(_content.get("chat", false)):
			_on_more()
		elif cards.size() > 1:
			_turn(1)
		else:
			_hello()
		return
	_select(_front(npc, data))


## Outro pedido da mesma pessoa: um sai por um lado, o outro entra pelo outro.
func _turn(direction: int, from: float = 0.0) -> void:
	var cards := _cards(_npc, _read())
	var at := cards.find(_sel)
	if cards.size() < 2 or at < 0:
		return
	(balloon.find_child("BalloonHolder", true, false) as Control).position.x = from
	_select(cards[posmod(at + direction, cards.size())], "deal:%d" % direction)


## O dedo sumiu sem soltar (aba trocada, app em segundo plano): tudo volta ao lugar.
func _cancel_drag() -> void:
	_drag_from = ""
	_drag_move = ""
	_anim.stop([balloon.get_instance_id(), ^"position"])
	_anim.stop([_sway_box.get_instance_id(), ^"position:x"])
	_sway_box.position.x = 0.0
	if not _layout.is_empty():
		balloon.position = _layout.balloon


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_cancel_drag()


func _gui_input(event: InputEvent) -> void:
	_pointer(event, "page")


## Toque e arrasto: o balão troca o pedido, a pessoa troca a pessoa.
func _pointer(event: InputEvent, source: String) -> void:
	if not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	var at: Vector2 = event.global_position - global_position
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			# O balão deixa o toque passar: quem cuida dele é o sinal do próprio balão.
			if source == "page" and balloon.visible and Rect2(balloon.position, balloon.size).has_point(at):
				return
			if _drag_from != "":
				_cancel_drag()
			if at.y < 150.0 or at.y > size.y - float(_layout.up) - 186.0:
				return
			_drag_from = source
			_drag_start = at
			_drag_move = ""
		elif source == _drag_from:
			_release(at)
		return
	if source != _drag_from:
		return
	var dx := at.x - _drag_start.x
	if _drag_move == "":
		if absf(dx) < 6.0:
			return
		var card := _drag_start.y >= float(_layout.ptop) - 4.0
		if card and not bool(_content.get("gold", false)) and _cards(_npc, _read()).size() > 1:
			_drag_move = "balloon"
		elif _person.visible and _mid != "news" and _faces.visible:
			_drag_move = "person"
		else:
			return
	if _drag_move == "balloon":
		balloon.position.x = (_layout.balloon as Vector2).x + dx * 0.6
	else:
		_sway_box.position.x = dx * 0.55


func _release(at: Vector2) -> void:
	var dx := at.x - _drag_start.x
	var move := _drag_move
	var source := _drag_from
	_drag_from = ""
	_drag_move = ""
	var far := absf(dx) > SWIPE
	var direction := 1 if dx < 0.0 else -1
	if move == "balloon":
		if far:
			var from := balloon.position.x - (_layout.balloon as Vector2).x
			balloon.position = _layout.balloon
			_turn(direction, from)
		else:
			_anim.to(balloon, ^"position", _layout.balloon, 200, HomeAnim.EASE_OUT)
	elif move == "person":
		_anim.to(_sway_box, ^"position:x", 0.0, 200, HomeAnim.EASE_OUT)
		if far:
			var data := _read()
			var order: Array[String] = []
			for entry: Dictionary in data.requests:
				if not str(entry.npc) in order:
					order.append(str(entry.npc))
			for npc: String in _prize_people(data):
				if not npc in order:
					order.append(npc)
			order.sort_custom(func(a: String, b: String) -> bool: return _place_of(a) < _place_of(b))
			var here := order.find(_npc)
			if here >= 0 and order.size() > 1:
				_on_face(order[posmod(here + direction, order.size())])
	elif absf(dx) < TAP and source == "page":
		if bool(_content.get("chat", false)):
			_on_more()
		elif _drag_start.y < float(_layout.ptop):
			_hello()


# --- O que a dança dos prêmios pede (`MissionDance.PageStage`) --------------------------------------------------

## Quem está no meio: a pessoa, "tiro" ou "news".
func who() -> String:
	return _mid


## O lugar parado de quem está no meio, na tela (sem o balanço).
func person_rect() -> Rect2:
	var rect := Rect2(Vector2(180.0 - float(_layout.hp) * 0.4, MissionLayout.OVERHANG), Vector2(float(_layout.hp) * 0.8, _layout.hp))
	if _mid != "tiro" and _mid_art != null:
		rect = _seat(_mid, _mid_art)
	return Rect2(_clip.global_position + rect.position, rect.size)


## No meio da fila de carimbos: um desce, o outro sobe, e a etiqueta e o rosto escolhido acompanham.
func turn_to(npc: String) -> void:
	_npc = npc
	_rise = 300.0
	_set_mid(npc, null if npc == "tiro" else QuestArt.person(npc), false)
	_rise = RISE
	_faces.select(npc)
	_anim.run(&"rename", 170, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, func() -> void:
		balloon.rename(str(QuestArt.look(npc).tag)))


func joy() -> void:
	if _mid == "tiro":
		if _animator != null:
			_animator.react(&"pet")
	else:
		_joy(620.0)


## Saiu pelo Ir: balão e rostos descem, a trilha vira a faixa e a sala clareia. `flies` = a pessoa já foi voando.
func fold(flies: bool) -> void:
	clear_middle(flies)
	road.fold()
	var light := _soft.modulate.a
	_anim.run(&"soft", 190, func(p: float) -> void: _soft.modulate.a = light * (1.0 - p), HomeAnim.EASE)


## O meio fica livre (a caixinha vem, ou você foi embora).
func clear_middle(flies: bool = false) -> void:
	_folded = true
	balloon.leave()
	shelf.leave()
	balloon.show_tail(true)
	_shelved = false
	_faces.leave()
	_set_rays(false)
	if _mid == "tiro":
		_leave_tiro()
	elif flies:
		_anim.stop(&"person")
		_person.visible = false
	elif _person.visible:
		_sink(func() -> void:
			_sinking = false
			_person.visible = false)
	_mid = ""
	_mid_art = null


## Onde a novidade fica no meio, na tela.
func news_rect(art: Texture2D) -> Rect2:
	var rect := _seat("news", art)
	return Rect2(_clip.global_position + rect.position, rect.size)


## A novidade chegou voando: já está no lugar.
func put_news(art: Texture2D) -> void:
	_anim.stop(&"person")
	_mid = "news"
	_mid_art = art
	_put_person()


## Cortada no meio: cada peça no estado final, já.
func settle() -> void:
	for key: StringName in [&"soft", &"person", &"rename"]:
		_anim.stop(key)
	_soft.modulate.a = 1.0
	road.settle()
	_sinking = false
	if _mid == "" or _mid == "tiro":
		_person.visible = false
	else:
		_put_person()


## Acabou: o que mudou enquanto ela corria aparece agora, e o que saiu volta.
func _dance_over() -> void:
	_content = {}
	if _folded:
		_folded = false
		_faces.enter()
		road.enter()
		_soft.modulate.a = 1.0
	_refresh()
	if _want != "":
		var wanted := _want
		_want = ""
		show_request(wanted)


# --- Lugar e movimento contínuo ------------------------------------------------------------------------------

static func _dress(node: TextureRect, host: Control, node_name: String) -> void:
	node.name = node_name
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	host.add_child(node)


func _place() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_sit()
	var x0: float = _layout.x0
	for back: TextureRect in [_home, _soft]:
		var native := back.texture.get_size()
		var shown := native * maxf(size.x / native.x, size.y / native.y)
		back.position = (size - shown) / 2.0
		back.size = shown
	_rays.position = Vector2(x0 - 100.0, float(_layout.ptop) - 400.0)
	shelf.position = _layout.shelf
	balloon.position = _layout.balloon
	_faces.position = Vector2(x0, _layout.faces_y)
	road.position = (_layout.road as Rect2).position
	if _person.visible:
		_anim.stop(&"person")
		_put_person()
	if _tiro != null:
		_tiro.position = _tiro_at()


## O lugar da pessoa: atrás do balão ou, com a prateleira, atrás dela.
func _sit() -> void:
	_layout = MissionLayout.of(size, _shelved)
	var box: Rect2 = _layout.person_box
	_clip.position = box.position
	_clip.size = box.size
	_sway_box.size = box.size
	_sway_box.pivot_offset = Vector2(180.0, box.size.y)


## Só trabalha com a tela à vista e algo balançando ou girando.
func _wake() -> void:
	set_process(_shown and not Motion.reduced and ((_person.visible and _mid != "news") or _rays.visible))


func _process(delta: float) -> void:
	if _person.visible and _mid != "news":
		_clock = fmod(_clock + delta, SWAY)
		var p := _clock / SWAY
		_sway_box.rotation_degrees = float(HomeAnim.keys([0.0, 0.5, 1.0], [-0.9, 1.1, -0.9], p, HomeAnim.EASE_IN_OUT))
		_sway_box.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.5, 1.0], [1.0, 1.008, 1.0], p, HomeAnim.EASE_IN_OUT))
	else:
		_sway_box.rotation = 0.0
		_sway_box.scale = Vector2.ONE
	if _rays.visible:
		_turning = fmod(_turning + delta / RAY_TURN, 1.0)
		_rays.rotation = _turning * TAU
