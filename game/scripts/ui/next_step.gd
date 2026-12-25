class_name NextStep
extends Button
## A faixa "o jogo fala" (na aba Tiro, abaixo da linha 1 do HUD): o próximo passo da HISTÓRIA dito por quem pede,
## com a contagem e um botão (Ir, Pegar ou Espaço). O resto da faixa abre o mini-cartão (`StepCardUi`). Os avisos
## (`Notice`) usam a mesma faixa: ela vira, mostra e volta ao passo. A fala das lições (`show_voice`) também, e essa
## aparece em qualquer aba. O desenho é do `SpeakerStrip`.
## Só lê (`QuestGuide.current()`); quem muda o jogo é o `GameState.claim_quest` do toque.

signal notice_tapped
signal voice_next  ## tocou em "Entendi" na fala de uma lição

const POS := Vector2(8.0, 86.0)
const HEIGHT := 58.0
const MAX_WIDTH := 400.0

var shown_on_screen: bool = true:
	set(value):
		shown_on_screen = value
		_sync()

var strip: SpeakerStrip
var _guide: Dictionary = {"state": "hidden", "id": ""}
var _notice: Dictionary = {}
var _voice: Dictionary = {}
var _kind := ""  # o que a faixa mostrou por último: "notice", "voice" ou "step"
var voice_row := true:  # a fala continua com a roda de comidas aberta, que recolhe só o passo
	set(value):
		if value == voice_row: return
		voice_row = value
		_sync()
var _row_shown := true  # a linha 2 do HUD está à vista (folha, painel ou bandeja escondem a faixa junto)
var _leaving := false
var _queued := false
var _row_tween: Tween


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
	var beat := Timer.new()
	beat.wait_time = 4.0
	beat.autostart = true
	beat.timeout.connect(func() -> void:
		if is_visible_in_tree() and _notice.is_empty() and _voice.is_empty() and not Motion.reduced and _is_ready():
			Motion.bounce(self))
	add_child(beat)
	Events.state_changed.connect(refresh)


func _ready() -> void:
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


func _is_ready() -> bool:
	return str(_guide.state) in ["ready", "shared_ready"]


## Lê o passo atual e redesenha. Só lê: nunca entrega nada daqui.
func refresh() -> void:
	var perf := PerfRecorder.begin()
	_refresh_inner()
	PerfRecorder.end("next_step.refresh", perf)


func _refresh_inner() -> void:
	_guide = QuestGuide.current()
	_sync()
	# Primeira vez que só faltam as patinhas: o balão da vovó abre sozinho com o desafio do dia.
	if str(_guide.state) == "challenge" and shown_on_screen and is_inside_tree() and is_visible_in_tree() \
			and not GameState.progress.seen.get("ui:paws_challenge", false):
		GameState.mark_seen(["ui:paws_challenge"])
		_open_challenge.call_deferred(true)


## Aviso na faixa: {text, icon, tone, tint}. Quem controla o tempo é o `Notice`.
func show_notice(data: Dictionary) -> void:
	var icon: Texture2D = data.icon
	_notice = {"key": "notice:" + str(data.text), "item": icon, "text": str(data.text), "tone": str(data.get("tone", "")),
		"tint": data.get("tint", ["#fff3cd", "#ffd57c"]), "notice": true}
	_queue_sync()


func clear_notice() -> void:
	if _notice.is_empty():
		return
	_notice = {}
	_queue_sync()


func has_notice() -> bool:
	return not _notice.is_empty()


## A fala de uma lição na faixa, dita por `npc`. Vale em qualquer aba (ordem: aviso > fala > passo) e fica até
## `clear_voice`. Com `button` = "next" aparece "Entendi", e o toque nele emite `voice_next`.
func show_voice(npc: String, text: String, button: String = "") -> void:
	var next := _speaker(npc)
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


## Várias mudanças no mesmo quadro viram uma troca só.
func _queue_sync() -> void:
	if _notice.is_empty():
		if not _queued:
			_queued = true
			_sync.call_deferred()
		return
	_sync()


func _sync() -> void:
	_queued = false
	if strip == null:
		return
	var kind := ""
	if shown_on_screen and not _notice.is_empty():
		kind = "notice"
	elif (_row_shown or voice_row) and not _voice.is_empty():
		kind = "voice"
	elif _row_shown and shown_on_screen and str(_guide.state) != "hidden":
		kind = "step"
	if kind != "":
		_kind = kind
		_leaving = false
		var content := _notice if kind == "notice" else (_voice if kind == "voice" else _step_content())
		if not visible:
			strip.arriving(content)
		visible = true
		strip.staying()
		strip.set_content(content)
	elif visible and _row_shown and not _leaving and (_kind == "voice" or shown_on_screen):
		# Acabou o aviso ou a fala e não há passo para mostrar aqui: a faixa sai andando.
		_leaving = true
		strip.leave(func() -> void:
			if not _leaving:
				return
			_leaving = false
			visible = false
			strip.reset())
	elif not _leaving or not _row_shown or (_kind != "voice" and not shown_on_screen):
		_leaving = false
		visible = false
		if str(_guide.state) == "hidden":
			strip.reset()


## Quem fala: plaquinha, cor e busto (ou o rosto num disco, para quem ainda não tem busto).
static func _speaker(npc: String) -> Dictionary:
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


## O passo da história no formato da faixa.
func _step_content() -> Dictionary:
	var state := str(_guide.state)
	var id := str(_guide.id)
	var goal: Dictionary = _guide.goal
	var quest: Dictionary = Database.quests.get(id, {})
	var target := int(_guide.target)
	var result := _speaker(str(_guide.npc))
	result.merge({"text": str(goal.get("label", quest.get("name", ""))),
		"fallback": str(quest.get("name", "")), "have": int(_guide.value), "need": target,
		"btn": "go", "btn_text": "Ir"})
	if target >= 2 and target <= 6:
		result["pips"] = ProgressionUi.goal_icon(goal)
	if state == "challenge":
		result["btn"] = ""
		result["btn_text"] = ""
		result["fallback"] = str(goal.get("label", ""))
	elif state == "blocked_storage":
		result["btn"] = "space"
		result["btn_text"] = "Espaço"
	elif _is_ready():
		result["btn"] = "claim"
		result["btn_text"] = "Pegar"
		if (quest.get("goals", []) as Array).size() > 1:  # tudo feito: o nome da missão, não só o primeiro objetivo
			result["text"] = str(quest.get("name", result["text"]))
	return result


## Passo concluído, sem texto: a medalha do ✓ salta ao lado do busto, com faíscas, e some em ~1 s.
func flash_done() -> void:
	if not is_visible_in_tree():
		return
	var mark := UiKit.icon(load(HomeUi.DIR + "step_done.png"), 34)
	mark.name = "DoneMark"
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mark)
	mark.position = Vector2(86.0, -22.0)
	mark.size = Vector2(34.0, 34.0)
	mark.z_index = 3
	strip.celebrate()
	mark.pivot_offset = mark.size / 2.0
	if Motion.reduced:
		get_tree().create_timer(0.8).timeout.connect(mark.queue_free)
		return
	mark.scale = Vector2.ZERO
	var tween := mark.create_tween()
	tween.tween_property(mark, "scale", Vector2(1.25, 1.25), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(mark, "scale", Vector2.ONE, 0.1)
	tween.tween_interval(0.5)
	tween.tween_property(mark, "modulate:a", 0.0, 0.25)
	tween.tween_callback(mark.queue_free)


func _host() -> Control:
	var host := get_tree().root.find_child("Main", true, false) as Control
	return host if host != null else get_parent() as Control


func _open_challenge(first: bool) -> void:
	if str(_guide.state) != "challenge" or not is_inside_tree():
		return
	Popover.open(_host(), self, StepCardUi.build_challenge(_guide.challenge, first), 0.0)


## Botão da faixa: Ir (o mesmo destino do Ir do mini-cartão), Pegar ou Espaço.
## Toque duplo no Pegar: o segundo não pode disparar o "Ir" do passo seguinte, que nasce no mesmo lugar.
const DOUBLE_TAP_MSEC := 500
var _claimed_at := -DOUBLE_TAP_MSEC


func _on_action(kind: String) -> void:
	if kind == "next":
		voice_next.emit()
		return
	var id := str(_guide.id)
	if id == "":
		return
	if kind == "go" and Time.get_ticks_msec() - _claimed_at < DOUBLE_TAP_MSEC:
		return
	match kind:
		"claim":
			_claimed_at = Time.get_ticks_msec()
			ProgressionUi.claim_quest_fx(id, get_global_rect().get_center())
		"space":
			var shortage := GameState.quest_reward_shortage(id)
			if not shortage.is_empty():
				Places.go({"storage": str(shortage.depot)})
		"go":
			Places.go(Places.quest_target(id))


## Toque no resto da faixa: o aviso faz o que ele faz; pronto entrega; senão abre o mini-cartão.
func _on_pressed() -> void:
	if not _notice.is_empty():
		notice_tapped.emit()
		return
	if not _voice.is_empty():
		return  # a fala da lição só espera a pessoa fazer (ou o "Entendi")
	var id := str(_guide.id)
	if id == "":
		return
	if str(_guide.state) == "challenge":
		_open_challenge(false)
		return
	if _is_ready():
		ProgressionUi.claim_quest_fx(id, get_global_rect().get_center())
		return
	Popover.open(_host(), self, NextStep.card(id), 0.0)


## Mini-cartão da madeira ilustrada (`StepCardUi`): retrato + fala, uma linha por objetivo com barra, prêmios, `?` e
## `Ir` (ou "Liberar espaço"). Estático: dá para montar sem a casca. Os botões fecham o `PopoverCatcher` mais próximo.
static func card(id: String) -> Control:
	return StepCardUi.build(id)


static func _close_popover() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var catcher := tree.root.find_child("PopoverCatcher", true, false)
	if catcher:
		catcher.queue_free()
