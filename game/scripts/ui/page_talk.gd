class_name PageTalk
extends Control
## Alguém explica uma tela por dentro: a mesma faixa da home, em cima, uma fala por vez. A pessoa manda no ritmo: a
## fala só troca com um toque em qualquer lugar (setinha pulando na ponta da faixa). Nada escurece, nada tem botão.
##
## Cada fala: {text, enter: Callable (a tela mostra o que está sendo dito), hold: segundos até valer o toque,
## target: Callable -> Rect2 (só vale tocar ali; a mãozinha mostra onde), hit: Callable(ponto) -> bool}.
## Nós: `PageTalk`, `SpeakerStrip`, `TalkMore` (setinha), `TalkHint` ("Toque para continuar").

signal beat_changed(index: int)
signal finished

const TOP := 84.0  ## a faixa fica onde a da home fica
const MARGIN := 8.0
const HOLD := 0.7
const HINT_AFTER := 2.2

## Telas com coisa própria no alto mudam a altura da faixa; `hint_under` = o "Toque para continuar" embaixo dela.
var top := TOP
var hint_under := false
var strip: SpeakerStrip
var index := -1
var hint_spot := Vector2.INF  ## outro lugar para o "Toque para continuar"
var _npc := ""
var _beats: Array = []
var _more: TextureRect
var _hint: Panel
var _hand: GuideHand
var _age := 0.0
var _clock := 0.0
var _down := false


func _init() -> void:
	name = "PageTalk"
	mouse_filter = Control.MOUSE_FILTER_STOP
	var holder := Control.new()
	holder.name = "TalkHolder"
	holder.position = Vector2(MARGIN, TOP)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	strip = SpeakerStrip.new()
	holder.add_child(strip)
	_more = TextureRect.new()
	_more.name = "TalkMore"
	_more.texture = load("res://assets/sprites/ui/cook_v2/cv_arrow.png") as Texture2D
	_more.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_more.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_more.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_more.size = Vector2(38, 38)
	_more.pivot_offset = _more.size / 2.0
	add_child(_more)
	_hint = HomeUi.patch(self, Rect2(0, 0, 186, 28), Color(Palette.WOOD_INK, 0.86), 14)
	_hint.name = "TalkHint"
	HomeUi.text(_hint, "Toque para continuar", Rect2(0, 0, 186, 28), 15, Palette.WOOD_CREAM)
	_hint.modulate.a = 0.0
	_hand = GuideHand.new()
	add_child(_hand)
	hide()


func start(npc: String, beats: Array) -> void:
	_npc = npc
	_beats = beats
	index = -1
	show()
	_next()


func running() -> bool:
	return index >= 0 and index < _beats.size()


func place(area: Vector2) -> void:
	size = area
	(strip.get_parent() as Control).position.y = top
	strip.set_width(minf(area.x - MARGIN * 2.0, 404.0))
	if hint_spot != Vector2.INF:
		_hint.position = hint_spot
	elif hint_under:
		_hint.position = Vector2((area.x - _hint.size.x) * 0.5, top + 76.0)
	else:
		_hint.position = Vector2(minf(area.x - _hint.size.x - 14.0, 210.0), top - 38.0)  # na parede livre, ao lado de quem fala


## A fala atual já pode ser passada?
func ready_for_tap() -> bool:
	return running() and _age >= float(_beats[index].get("hold", HOLD))


## Onde a fala atual pede o toque (vazio = em qualquer lugar).
func target_rect() -> Rect2:
	if not running() or not _beats[index].has("target"): return Rect2()
	return (_beats[index].target as Callable).call()


## Passa a fala (toque, teste).
func advance() -> void:
	if running():
		_next()


## Fecha no meio, sem contar como terminada.
func stop() -> void:
	index = -1
	_hand.rest()
	hide()


## Troca só o texto da fala atual (ex.: a resposta ao toque da pessoa).
func say(text: String) -> void:
	var content := NextStep.speaker(_npc)
	content["text"] = text
	content["right"] = 30.0  # a setinha
	strip.set_content(content)


func _next() -> void:
	index += 1
	_age = 0.0
	_hint.modulate.a = 0.0
	_hand.rest()
	if index >= _beats.size():
		hide()
		finished.emit()
		return
	var beat: Dictionary = _beats[index]
	say(str(beat.text))
	if beat.has("enter"):
		(beat.enter as Callable).call()
	beat_changed.emit(index)


func _process(delta: float) -> void:
	if not running():
		return
	_age += delta
	_clock += delta
	var beat: Dictionary = _beats[index]
	var aimed := beat.has("target")
	var open := ready_for_tap()
	_more.visible = open and not aimed
	_more.position = Vector2(MARGIN + strip.size.x - 33.0, top + strip.size.y - 25.0)
	_more.scale = Vector2.ONE * (1.0 if Motion.reduced else 1.0 + 0.09 * absf(sin(_clock * 3.2)))
	var wanted := 1.0 if open and not aimed and _age > float(beat.get("hold", HOLD)) + HINT_AFTER else 0.0
	_hint.modulate.a = move_toward(_hint.modulate.a, wanted, delta * 4.0)
	if aimed:
		var spot := target_rect()
		if spot.has_area() and open: _hand.tap(spot.get_center())
		else: _hand.rest()


func _gui_input(event: InputEvent) -> void:
	var touch := event as InputEventMouseButton
	if touch == null or touch.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if touch.pressed:
		_down = true
		return
	if not _down or not ready_for_tap():
		_down = false
		return
	_down = false
	var beat: Dictionary = _beats[index]
	if beat.has("hit") and not bool((beat.hit as Callable).call(touch.position)):
		return
	Haptics.tap()
	_next()
