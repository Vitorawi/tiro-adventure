class_name FountainCloseUp
extends Node
## A fonte da Praça de perto. Tocar na fonte faz o jato subir, a câmera chega perto e a cena aprovada (a árvore, a água e o
## Tiro brincando) aparece por cima do jogo. Ela é uma página própria (web/fonte.js, feita por tools/fonte_de_perto.py):
## só existe na versão Web. Fora dela, ou se não abrir, o toque continua só espirrando água.

const PREFETCH_DELAY := 5.0 # segundos depois de entrar na Praça para guardar os arquivos da cena no aparelho
const ZOOM_SECONDS := 1.1
const BACK_SECONDS := 0.7
const SPRAY_EVERY := 1.1 # enquanto carrega, a fonte continua espirrando
const RESTING_FPS := 10 # com a cena aberta, o jogo atrás só mantém o relógio
const HINT_TIMES := 2 # a dica "Toque no chão..." só aparece nas primeiras vezes
const SEEN := "ui:fountain_close:%d"

enum {CLOSED, OPENING, OPEN}

var stage := CLOSED
var _room: RoomView
var _fountain: ParkFountain
var _answer_js: JavaScriptObject # guardado aqui: a página só alcança o retorno enquanto a referência existir
var _failed := false
var _back_center := Vector2.ZERO
var _back_zoom := 1.0
var _old_fps := 0
var _spray_wait := 0.0


func setup(room: RoomView, fountain: ParkFountain) -> void:
	name = "FountainCloseUp"
	_room = room
	_fountain = fountain
	set_process(false)


func _ready() -> void:
	if not _page_exists():
		return
	_answer_js = JavaScriptBridge.create_callback(func(args: Array) -> void: heard(str(args[0])))
	JavaScriptBridge.get_interface("window").tiroFonteDisse = _answer_js
	await get_tree().create_timer(PREFETCH_DELAY).timeout
	JavaScriptBridge.eval("window.TiroFonte.guarda()", true)


func _exit_tree() -> void:
	leave()


static func _page_exists() -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("!!(window.TiroFonte && window.TiroFonte.pode())", true))


func can_open() -> bool:
	return stage == CLOSED and not _failed and _answer_js != null


## Começa a chegar perto. A página só monta a cena depois que a câmera chega, para as duas coisas não brigarem; ela aparece
## quando a página avisar que está pronta.
func open() -> void:
	stage = OPENING
	_spray_wait = SPRAY_EVERY
	set_process(true)
	_back_center = _room.camera_center()
	_back_zoom = _room.camera_zoom()
	_room.fly_to(_fountain.position + Vector2(0, -60), _back_zoom * 1.9, ZOOM_SECONDS)
	var hint := not GameState.progress.seen.has(SEEN % HINT_TIMES)
	if _answer_js != null:
		JavaScriptBridge.eval("window.TiroFonte.abre(%s, %s, %d, (como) => window.tiroFonteDisse(como))" % [Motion.reduced, hint, int(ZOOM_SECONDS * 1000.0)], true)


## O que a página conta: "pronta" (já cobre o jogo), "saiu" (começou a sumir) ou "falhou".
func heard(what: String) -> void:
	if stage == CLOSED:
		return
	if what == "pronta":
		stage = OPEN
		set_process(false)
		for time: int in range(1, HINT_TIMES + 1):
			if not GameState.progress.seen.has(SEEN % time):
				GameState.mark_seen([SEEN % time] as Array[String])
				break
		_old_fps = Engine.max_fps
		Engine.max_fps = RESTING_FPS
		RenderingServer.render_loop_enabled = false
		return
	_failed = what == "falhou"
	_rest()
	if _room.is_visible_in_tree():
		_room.fly_to(_back_center, _back_zoom, BACK_SECONDS)


## A Praça saiu da tela: a cena vai junto.
func leave() -> void:
	if stage == CLOSED:
		return
	_rest()
	if _answer_js != null:
		JavaScriptBridge.eval("window.TiroFonte.fecha()", true)


func _rest() -> void:
	if stage == OPEN:
		RenderingServer.render_loop_enabled = true
		Engine.max_fps = _old_fps
	stage = CLOSED
	set_process(false)


func _process(delta: float) -> void:
	_spray_wait -= delta
	if _spray_wait <= 0.0:
		_spray_wait = SPRAY_EVERY
		_fountain.spray()
