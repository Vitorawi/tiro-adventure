class_name FountainCloseUp
extends Node
## A fonte da Praça de perto. Tocar na fonte faz o jato subir, a câmera chega perto e a cena aprovada (a árvore, a água e o
## Tiro brincando) aparece por cima do jogo. Ela é uma página própria (web/fonte.js, feita por tools/fonte_de_perto.py).
## No navegador ela abre na própria página do jogo; no app de iPhone, num navegador embutido (tools/ios/FonteDePerto.swift),
## que conversa com o jogo por arquivos em `BOX`. No computador o toque só espirra água.

const PREFETCH_DELAY := 5.0 # segundos depois de entrar na Praça para guardar os arquivos da cena no aparelho
const ZOOM_SECONDS := 1.1
const BACK_SECONDS := 0.7
const SPRAY_EVERY := 1.1 # enquanto carrega, a fonte continua espirrando
const RESTING_FPS := 10 # com a cena aberta, o jogo atrás só mantém o relógio
const HINT_TIMES := 2 # a dica "Toque no chão..." só aparece nas primeiras vezes
const GIVE_UP := 20.0 # sem resposta nenhuma da página, desiste e avisa
const BOX := "user://fonte/"
const FAILED_TEXT := "A fonte não abriu. Toque de novo"
const NO_PAGE_TEXT := "A fonte de perto não abre neste aparelho"
const SEEN := "ui:fountain_close:%d"

enum {CLOSED, OPENING, OPEN}
enum Host {NONE, WEB, APP}

var stage := CLOSED
var _room: RoomView
var _fountain: ParkFountain
var _answer_js: JavaScriptObject # guardado aqui: a página só alcança o retorno enquanto a referência existir
var _host := Host.NONE
var _asked := 0 # número do último pedido ao app; a resposta traz o número do pedido que ela atende
var _open_asked := 0
var _waited := 0.0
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
	if _page_exists():
		_host = Host.WEB
		_answer_js = JavaScriptBridge.create_callback(func(args: Array) -> void: heard(str(args[0])))
		JavaScriptBridge.get_interface("window").tiroFonteDisse = _answer_js
	elif OS.get_name() == "iOS" and FileAccess.file_exists(BOX + "app"):
		_host = Host.APP
	else:
		return
	await get_tree().create_timer(PREFETCH_DELAY).timeout
	if _host == Host.WEB:
		JavaScriptBridge.eval("window.TiroFonte.guarda()", true)
	elif stage == CLOSED and _room.is_visible_in_tree():
		_ask("prepara")


func _exit_tree() -> void:
	leave()


static func _page_exists() -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("!!(window.TiroFonte && window.TiroFonte.pode())", true))


func can_open() -> bool:
	return stage == CLOSED and _host != Host.NONE


## Tocaram na fonte. No celular o toque nunca fica sem resposta: ou a cena abre, ou um aviso diz por quê.
func touched() -> void:
	if can_open():
		open()
	elif stage == CLOSED and (OS.has_feature("web") or OS.get_name() == "iOS"):
		Events.toast_requested.emit(NO_PAGE_TEXT)


## Começa a chegar perto. A página só monta a cena depois que a câmera chega, para as duas coisas não brigarem; ela aparece
## quando a página avisar que está pronta.
func open() -> void:
	stage = OPENING
	_spray_wait = SPRAY_EVERY
	_waited = 0.0
	set_process(true)
	_back_center = _room.camera_center()
	_back_zoom = _room.camera_zoom()
	_room.fly_to(_fountain.position + Vector2(0, -60), _back_zoom * 1.9, ZOOM_SECONDS)
	var hint := not GameState.progress.seen.has(SEEN % HINT_TIMES)
	if _host == Host.APP:
		_ask("abre %s %s %d" % [Motion.reduced, hint, int(ZOOM_SECONDS * 1000.0)])
		_open_asked = _asked
	elif _host == Host.WEB:
		JavaScriptBridge.eval("window.TiroFonte.abre(%s, %s, %d, (como) => window.tiroFonteDisse(como))" % [Motion.reduced, hint, int(ZOOM_SECONDS * 1000.0)], true)


## O que a página conta: "pronta" (já cobre o jogo), "saiu" (começou a sumir) ou "falhou".
func heard(what: String) -> void:
	if stage == CLOSED:
		return
	if what == "pronta":
		stage = OPEN
		set_process(_host == Host.APP)
		for time: int in range(1, HINT_TIMES + 1):
			if not GameState.progress.seen.has(SEEN % time):
				GameState.mark_seen([SEEN % time] as Array[String])
				break
		_old_fps = Engine.max_fps
		# No app o jogo e a cena dividem a mesma linha de execução: segurar os quadros do jogo travaria o dedo na cena.
		if _host != Host.APP:
			Engine.max_fps = RESTING_FPS
		RenderingServer.render_loop_enabled = false
		return
	_rest()
	if _room.is_visible_in_tree():
		_room.fly_to(_back_center, _back_zoom, BACK_SECONDS)
		if what == "falhou":
			Events.toast_requested.emit(FAILED_TEXT)


## A Praça saiu da tela: a cena vai junto.
func leave() -> void:
	if stage == CLOSED:
		return
	_rest()
	_close_page()


func _close_page() -> void:
	if _host == Host.APP:
		_ask("fecha")
	elif _host == Host.WEB:
		JavaScriptBridge.eval("window.TiroFonte.fecha()", true)


func _rest() -> void:
	if stage == OPEN:
		RenderingServer.render_loop_enabled = true
		Engine.max_fps = _old_fps
	stage = CLOSED
	set_process(false)


func _process(delta: float) -> void:
	if _host == Host.APP:
		_listen()
	if stage != OPENING:
		return
	_waited += delta
	if _waited > GIVE_UP:
		heard("falhou")
		_close_page()
		return
	_spray_wait -= delta
	if _spray_wait <= 0.0:
		_spray_wait = SPRAY_EVERY
		_fountain.spray()


# --- A conversa com o app ---

## O pedido aparece inteiro de uma vez (escreve ao lado e troca o nome): o app nunca lê pela metade.
func _ask(what: String) -> void:
	_asked = maxi(_asked + 1, Time.get_ticks_msec())
	var file := FileAccess.open(BOX + "pedido.novo", FileAccess.WRITE)
	if file == null:
		return
	file.store_string("%d %s" % [_asked, what])
	file.close()
	DirAccess.rename_absolute(BOX + "pedido.novo", BOX + "pedido")


func _listen() -> void:
	if not FileAccess.file_exists(BOX + "resposta"):
		return
	var words := FileAccess.get_file_as_string(BOX + "resposta").split(" ", false)
	DirAccess.remove_absolute(BOX + "resposta")
	if words.size() == 2 and words[0].to_int() == _open_asked:
		heard(words[1])
