class_name AlbumArt
extends RefCounted
## Arte das fotos do álbum fora do index.pck: no editor e nos testes ela está no `res://` (tudo síncrono, como sempre);
## no jogo publicado fica em `art/album/*.webp` ao lado do jogo (data/album_files.json, gravado no export por
## tools/build_album_art.py) e é baixada uma por uma quando a foto aparece. As últimas texturas ficam num cache pequeno;
## o navegador guarda os arquivos (service worker e `web/packs.js`, cache `tiro-art-v1`).

const MAP := "res://data/album_files.json"
const MAX_PARALLEL := 3
const CACHE_LIMIT := 24  # ~1,4 MB cada (512 px com mipmaps)
const TIMEOUT := 40.0

## Só para testes: finge que o `res://` não tem a arte e lê os .webp da pasta `test_source` em vez de baixar.
static var test_remote := false
static var test_source := ""

static var files: Dictionary = {}
static var _map_read := false
static var _cache: Dictionary = {}    # caminho -> Texture2D, o mais antigo primeiro
static var _waiting: Dictionary = {}  # caminho -> Array[Callable]
static var _queue: Array[String] = []
static var _active := 0


static func _map() -> Dictionary:
	if not _map_read:
		_map_read = true
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAP))
		files = data if data is Dictionary else {}
	return files


## A imagem está no `res://` (dá para usar na hora)?
static func local(path: String) -> bool:
	return not test_remote and ResourceLoader.exists(path)


## A imagem existe, aqui ou para baixar?
static func known(path: String) -> bool:
	return path != "" and (local(path) or _map().has(path))


static func cached_count() -> int:
	return _cache.size()


## Esquece o cache e os pedidos (testes).
static func clear() -> void:
	_cache.clear()
	_waiting.clear()
	_queue.clear()
	_active = 0


## `on_ready(textura)`: na hora se a imagem está no `res://` ou no cache; senão depois do download (null se falhar).
## Quem pede não deve capturar nós numa lambda: passe um `WeakRef` com `bind`.
static func request(path: String, on_ready: Callable) -> void:
	if local(path):
		on_ready.call(load(path) as Texture2D)
		return
	if _cache.has(path):
		var texture: Texture2D = _cache[path]
		_cache.erase(path)
		_cache[path] = texture  # volta para o fim da fila de descarte
		on_ready.call(texture)
		return
	if not _map().has(path):
		on_ready.call(null)
		return
	if _waiting.has(path):
		_waiting[path].append(on_ready)
		return
	_waiting[path] = [on_ready]
	_queue.append(path)
	_pump()


static func _pump() -> void:
	while _active < MAX_PARALLEL and not _queue.is_empty():
		_active += 1
		_fetch(_queue.pop_front())


static func _fetch(path: String) -> void:
	var file := str(files.get(path, ""))
	if test_remote:
		_fetch_test(path, file)
		return
	var http := HTTPRequest.new()
	http.accept_gzip = false  # o navegador já descompacta
	http.download_chunk_size = 1 << 18  # sem threads o HTTPRequest lê um pedaço por quadro
	http.timeout = TIMEOUT
	Packs.add_child(http)
	http.request_completed.connect(_on_completed.bind(path, http))
	var url := file
	if OS.has_feature("web"):
		url = str(JavaScriptBridge.eval("new URL('%s', window.location.href).href" % file, true))
	if http.request(url) != OK:
		http.queue_free()
		_done.call_deferred(path, null)


static func _fetch_test(path: String, file: String) -> void:
	await Packs.get_tree().process_frame
	await Packs.get_tree().process_frame
	var full := test_source.path_join(file)
	_done(path, _decode(FileAccess.get_file_as_bytes(full)) if FileAccess.file_exists(full) else null)


static func _on_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, path: String, http: HTTPRequest) -> void:
	http.queue_free()
	var texture: Texture2D = null
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		texture = _decode(body)
	if texture != null:
		# Se o service worker ainda não controlava a página, garante a cópia no cache para a próxima vez.
		_keep([str(files[path])])
	else:
		push_warning("Arte do álbum não baixou: %s (%d/%d)" % [path, result, code])
	_done(path, texture)


static func _decode(bytes: PackedByteArray) -> Texture2D:
	var image := Image.new()
	if bytes.is_empty() or image.load_webp_from_buffer(bytes) != OK:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _done(path: String, texture: Texture2D) -> void:
	_active = maxi(0, _active - 1)
	if texture != null:
		_cache[path] = texture
		while _cache.size() > CACHE_LIMIT:
			_cache.erase(_cache.keys()[0])
	var callbacks: Array = _waiting.get(path, [])
	_waiting.erase(path)
	for callback: Callable in callbacks:
		callback.call(texture)
	_pump()


## Guarda no navegador a versão mostrada das fotos que o jogador já tem (inclui as do varal), para o álbum abrir offline.
static func prefetch_owned() -> void:
	var list: Array = []
	for id: String in GameState.album.photos:
		var level := GameState.photo_shown_rarity(id)
		if level <= 0:
			continue
		var path := PhotoCard.art_resource_path(id, level)
		if _map().has(path) and not local(path):
			list.append(str(files[path]))
	_keep(list)


static func _keep(list: Array) -> void:
	if OS.has_feature("web") and not list.is_empty():
		JavaScriptBridge.eval("window.TiroPacks && window.TiroPacks.prefetch(%s)" % JSON.stringify(list), true)
