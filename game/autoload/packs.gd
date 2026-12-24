extends Node
## Pacotes de arte sob demanda (autoload "Packs"). A arte usada só dentro dos minijogos não vai no index.pck: fica em
## `packs/<nome>.<hash>.pck` ao lado do jogo (data/packs.json diz o que é cada um; data/pack_files.json, gravado no
## export por tools/build_packs.py, diz o arquivo publicado). No editor, nos testes e em qualquer build com a arte no
## `res://`, tudo está pronto e nada aqui acontece.
##
## Na Web o download vai para `/tmp` (memória, fora do `user://`, que é carregado inteiro a cada abertura); o navegador
## guarda uma cópia no Cache Storage (service worker e `web/packs.js`), que serve as próximas vezes, também offline.

signal progress(pack: String, fraction: float)
signal mounted(pack: String)
signal failed(pack: String, reason: String)

const DEFS := "res://data/packs.json"
const FILES := "res://data/pack_files.json"
## Sem chegar byte nenhum por este tempo, o download falha (rede caiu no meio).
const STALL_SECONDS := 25.0
const PREFETCH_DELAY := 6.0

var folder := "/tmp/packs"

var _defs: Dictionary = {}
var _files: Dictionary = {}
var _mounted: Dictionary = {}
var _queue: Array[String] = []
var _current := ""
var _http: HTTPRequest
var _waiting: Dictionary = {}  # bilhete -> {names, ready, fail}
var _ticket := 0
var _stall := 0.0
var _received := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_defs = _read(DEFS).get("packs", {})
	_files = _read(FILES)
	if OS.has_feature("web"):
		_prefetch_later()


static func _read(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


func title(pack: String) -> String:
	return str(_defs.get(pack, {}).get("name", pack))


func bytes(pack: String) -> int:
	return int(_files.get(pack, {}).get("bytes", 0))


## A arte do pacote já pode ser usada (está no jogo ou o pacote foi montado)?
func ready_now(pack: String) -> bool:
	return _mounted.has(pack) or ResourceLoader.exists(str(_defs.get(pack, {}).get("probe", "")))


func has_all(packs: Array) -> bool:
	return packs.all(func(pack: Variant) -> bool: return ready_now(str(pack)))


## Baixa (um por vez) e monta o que faltar; `on_ready` quando todos estiverem prontos, `on_fail(motivo)` se algum falhar.
## Com tudo pronto chama `on_ready` na hora e devolve 0; senão devolve o bilhete que `forget` cancela.
func ensure(packs: Array, on_ready: Callable, on_fail: Callable = Callable()) -> int:
	var missing: Array[String] = []
	for pack: Variant in packs:
		if not ready_now(str(pack)):
			missing.append(str(pack))
	if missing.is_empty():
		on_ready.call()
		return 0
	_ticket += 1
	_waiting[_ticket] = {"names": missing, "ready": on_ready, "fail": on_fail}
	for pack: String in missing:
		if pack != _current and not pack in _queue:
			_queue.append(pack)
	_next.call_deferred()  # depois de devolver o bilhete (e de quem pediu ligar os sinais)
	return _ticket


## Desiste de um pedido. Se ninguém mais espera o download em andamento, ele para.
func forget(ticket: int) -> void:
	_waiting.erase(ticket)
	_queue = _queue.filter(func(pack: String) -> bool: return _wanted(pack))
	if _current != "" and not _wanted(_current):
		_drop_request(true)
		_current = ""
		_next.call_deferred()


func _wanted(pack: String) -> bool:
	return _waiting.values().any(func(entry: Dictionary) -> bool: return pack in entry.names)


func _next() -> void:
	if _current != "" or _queue.is_empty():
		return
	_current = _queue.pop_front()
	var info: Dictionary = _files.get(_current, {})
	if ready_now(_current):
		_done(_current)
		return
	if str(info.get("file", "")) == "":
		_fail(_current, "Este pacote não foi publicado")
		return
	DirAccess.make_dir_recursive_absolute(folder)
	_http = HTTPRequest.new()
	_http.download_chunk_size = 1 << 20  # sem threads o HTTPRequest lê um pedaço por quadro
	_http.accept_gzip = false  # o navegador já descompacta; o Godot tentaria de novo
	add_child(_http)
	_http.request_completed.connect(_on_completed)
	_stall = 0.0
	_received = 0
	set_process(true)
	var error := _http.request(_url(str(info.file)))
	if error != OK:
		_fail(_current, "Não foi possível baixar")


func _path(pack: String) -> String:
	return folder.path_join(str(_files.get(pack, {}).get("file", pack + ".pck")).get_file())


func _url(file: String) -> String:
	if not OS.has_feature("web"):
		return file
	return str(JavaScriptBridge.eval("new URL('%s', window.location.href).href" % file, true))


func _process(delta: float) -> void:
	if _current == "" or _http == null:
		return
	var received := _http.get_downloaded_bytes()
	_stall = 0.0 if received != _received else _stall + delta
	_received = received
	progress.emit(_current, clampf(float(received) / float(maxi(1, bytes(_current))), 0.0, 1.0))
	if _stall > STALL_SECONDS:
		_fail(_current, "A internet parou no meio")


func _on_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var pack := _current
	_drop_request(false)
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_fail(pack, "Sem conexão com o jogo")
		return
	if body.size() != bytes(pack):
		_fail(pack, "O download veio incompleto")
		return
	# O corpo vai para o arquivo e é solto em seguida (`HTTPRequest.download_file` não grava nada na Web).
	var path := _path(pack)
	var file := FileAccess.open(path, FileAccess.WRITE)
	var written := file != null and file.store_buffer(body)
	if file != null:
		file.close()
	body = PackedByteArray()
	if not written:
		_fail(pack, "Sem espaço para o download")
		return
	if not ProjectSettings.load_resource_pack(path, false):
		_fail(pack, "Não foi possível abrir o pacote")
		return
	progress.emit(pack, 1.0)
	_mounted[pack] = true
	# Se o service worker ainda não controlava a página, garante a cópia no cache para a próxima vez.
	_prefetch([str(_files[pack].file)])
	_done(pack)


func _done(pack: String) -> void:
	_current = ""
	set_process(false)
	mounted.emit(pack)
	for ticket: int in _waiting.keys():
		if not _waiting.has(ticket):
			continue
		var entry: Dictionary = _waiting[ticket]
		if has_all(entry.names):
			_waiting.erase(ticket)
			if (entry.ready as Callable).is_valid():
				(entry.ready as Callable).call()
	_next.call_deferred()


func _fail(pack: String, reason: String) -> void:
	_drop_request(true)
	_current = ""
	set_process(false)
	push_warning("Pacote '%s': %s" % [pack, reason])
	failed.emit(pack, reason)
	for ticket: int in _waiting.keys():
		if not _waiting.has(ticket) or not pack in _waiting[ticket].names:
			continue
		var entry: Dictionary = _waiting[ticket]
		_waiting.erase(ticket)
		if (entry.fail as Callable).is_valid():
			(entry.fail as Callable).call(reason)
	_queue = _queue.filter(func(other: String) -> bool: return _wanted(other))
	_next.call_deferred()


func _drop_request(delete_file: bool) -> void:
	if _http != null:
		_http.cancel_request()  # fecha o arquivo antes de apagar
		_http.queue_free()
		_http = null
	if delete_file and _current != "" and FileAccess.file_exists(_path(_current)):
		DirAccess.remove_absolute(_path(_current))


## Depois que o jogo abriu, o navegador guarda os pacotes no cache (sem trazê-los para a memória do jogo).
func _prefetch_later() -> void:
	await get_tree().process_frame
	await get_tree().create_timer(PREFETCH_DELAY).timeout
	var files: Array = []
	for pack: String in _defs:
		if _files.has(pack) and not ready_now(pack):
			files.append(str(_files[pack].file))
	_prefetch(files)
	# Arte das fotos que o jogador já tem (load: o script usa o GameState, que sobe depois deste autoload).
	load("res://scripts/ui/album_art.gd").prefetch_owned()


func _prefetch(files: Array) -> void:
	if OS.has_feature("web") and not files.is_empty():
		JavaScriptBridge.eval("window.TiroPacks && window.TiroPacks.prefetch(%s)" % JSON.stringify(files), true)
