extends SceneTree
## Fotos do álbum fora do index.pck (tools/build_album_art.py + AlbumArt): extração do WebP, cobertura do catálogo,
## exclusão do export e o caminho assíncrono (com os .webp extraídos no lugar do download).

const PRESETS := "res://export_presets.cfg"
const ALBUM := "res://assets/sprites/ui/album/"

var failures := 0
var art: GDScript
var card: GDScript
var view: GDScript
var state: Node
var db: Node


func _initialize() -> void:
	_run.call_deferred()
	create_timer(120).timeout.connect(func() -> void:
		print("ALBUM ART TEST: TEMPO ESGOTADO")
		quit(1))


func check(ok: bool, context: String) -> void:
	if not ok:
		failures += 1
		push_error("Arte remota: " + context)


func _files(folder: String, into: PackedStringArray) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		_files(folder.path_join(sub), into)
	for file: String in dir.get_files():
		into.append(folder.path_join(file))


func _frames(count: int = 8) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	art = load("res://scripts/ui/album_art.gd")
	card = load("res://scripts/ui/photo_card.gd")
	view = load("res://scripts/ui/album_view.gd")
	state.reset()
	state.progress.seen["intro"] = true
	state.dev_reset_album()
	_check_export()
	var out := ProjectSettings.globalize_path("user://album_art_test")
	var map_file := out.path_join("map.json")
	DirAccess.make_dir_recursive_absolute(out)
	var output: Array = []
	var python := "py" if OS.has_feature("windows") else "python3"
	var args := ["-X", "utf8", "-I", ProjectSettings.globalize_path("res://").path_join("../tools/build_album_art.py"), out, "--map=" + map_file]
	var code := OS.execute(python, args, output, true)
	check(code == 0, "build_album_art falhou: " + str(output))
	if code == 0:
		var files: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(map_file))
		_check_files(out, files)
		await _check_remote(out, files)
	check(JSON.parse_string(FileAccess.get_file_as_string("res://data/album_files.json")) == {}, "album_files.json versionado tem de ficar {}")
	print("album_art_test: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)


func _check_export() -> void:
	var presets := ConfigFile.new()
	check(presets.load(PRESETS) == OK, "export_presets.cfg ilegível")
	var patterns := str(presets.get_value("preset.0", "exclude_filter", "")).split(",")
	var all := PackedStringArray()
	_files("res://assets/sprites/ui/album", all)
	for path: String in all:
		if path.get_extension() != "png":
			continue
		var relative := path.trim_prefix("res://")
		var excluded := Array(patterns).any(func(pattern: String) -> bool: return relative.matchn(pattern.strip_edges()))
		var remote := path.begins_with(ALBUM + "rarities/") or path.begins_with(ALBUM + "illustrated/")
		check(excluded == remote, "exclude_filter: " + relative)
	var sources := PackedStringArray()
	for folder: String in ["res://scripts", "res://scenes", "res://autoload", "res://assets"]:
		_files(folder, sources)
	var regex := RegEx.create_from_string("(preload\\(\\s*\"|ext_resource[^\\n]*path=\")res://assets/sprites/ui/album/(rarities|illustrated)/")
	for path: String in sources:
		if path.get_extension() in ["gd", "tscn", "tres"]:
			check(regex.search(FileAccess.get_file_as_string(path)) == null, "carrega a arte do álbum direto: " + path)


func _check_files(out: String, files: Dictionary) -> void:
	for entry: Dictionary in db.album.photos:
		var wanted: Array[String] = []
		for key: String in ["common", "shiny", "rare", "holographic"]:
			wanted.append("%srarities/%s/%s.png" % [ALBUM, entry.id, key])
		wanted.append(str(entry.get("photo", {}).get("illustration", "")))
		for path: String in wanted:
			if path != "" and ResourceLoader.exists(path):
				check(files.has(path), "fora do mapa: " + path)
	for path: String in files:
		var image := Image.new()
		var error := image.load_webp_from_buffer(FileAccess.get_file_as_bytes(out.path_join(files[path])))
		check(error == OK and image.get_width() == 512 and image.get_height() == 512,
				"WebP inválido %s: %d %dx%d" % [files[path], error, image.get_width(), image.get_height()])
	print("imagens extraídas: %d" % files.size())


func _check_remote(out: String, files: Dictionary) -> void:
	art.set("files", files)
	art.set("_map_read", true)
	art.set("test_source", out)
	art.set("test_remote", true)
	var id := "h_arrival"
	state.dev_take_photo(id, 3)
	check(card.call("art_for", id, 3) == null, "sem a arte no res:// não há textura síncrona")
	# Carta normal: nasce no papel, recebe a textura depois.
	var made: Control = card.call("make", id, 176.0)
	root.add_child(made)
	var picture := made.find_child("Illustration", true, false) as TextureRect
	check(picture != null and picture.texture == null and made.find_child("ArtPaper", true, false) != null, "nasce sem textura, no papel")
	check(made.find_child("CardFrame", true, false) != null and made.find_child("CardFoil", true, false) != null, "moldura e brilho continuam")
	await _frames()
	check(picture != null and picture.texture != null and picture.texture.get_width() == 512, "a textura chega depois")
	# Segunda vez: vem do cache, na hora.
	var again: Control = card.call("make", id, 100.0)
	check((again.find_child("Illustration", true, false) as TextureRect).texture != null, "cache entrega na hora")
	again.free()
	# Carta liberada antes de a arte chegar não dá erro.
	art.call("clear")
	var gone: Control = card.call("make", id, 100.0)
	gone.free()
	await _frames()
	# Dentro de um SubViewport parado, a chegada pede outro desenho.
	art.call("clear")
	var viewport := SubViewport.new()
	viewport.size = Vector2i(176, 176)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	viewport.add_child(card.call("make", id, 176.0))
	await _frames()
	check(viewport.render_target_update_mode != SubViewport.UPDATE_DISABLED, "SubViewport redesenha quando a arte chega")
	viewport.free()
	# Foto que falta: miniatura cinza só depois de baixar a ilustração base.
	var missing := ""
	for entry: Dictionary in db.album.photos:
		if not state.album.has_photo(str(entry.id)) and files.has(str(entry.photo.get("illustration", ""))) and not view.call("secret_hidden", str(entry.id)):
			missing = str(entry.id)
			break
	check(missing != "", "há foto faltante com ilustração")
	var preview: Control = view.call("preview", missing, 100.0)
	root.add_child(preview)
	var watcher := preview.find_child("ArtWatcher", true, false) as VisibleOnScreenNotifier2D
	check(watcher != null and preview.find_child("ArtPaper", true, false) != null, "faltante remota espera no papel")
	if watcher != null:
		watcher.screen_entered.emit()  # sem tela no headless: o aviso é chamado à mão
	await _frames()
	var mini := preview.find_child("MissingIllustration", true, false) as TextureRect
	check(mini != null and mini.texture.get_width() == 24, "miniatura cinza chega depois")
	preview.free()
	made.free()
	# Grade (`lazy`): pede ao entrar na tela e solta ao sair.
	art.call("clear")
	var lazy: Control = card.call("make", id, 100.0, {"lazy": true, "thumb": true})
	root.add_child(lazy)
	var shot := lazy.find_child("Illustration", true, false) as TextureRect
	var spy := lazy.find_child("ArtWatcher", true, false) as VisibleOnScreenNotifier2D
	check(shot.texture == null, "grade não pede antes de aparecer")
	spy.screen_entered.emit()
	await _frames()
	check(shot.texture != null, "grade recebe ao aparecer")
	spy.screen_exited.emit()
	check(shot.texture == null, "grade solta ao sair")
	art.call("clear")
	spy.screen_entered.emit()
	spy.screen_exited.emit()
	await _frames()
	check(shot.texture == null, "saiu antes de chegar: não põe")
	lazy.free()
	# Limite do cache.
	art.call("clear")
	var got := [0]
	var paths := files.keys().slice(0, 30)
	for path: String in paths:
		art.call("request", path, func(texture: Texture2D) -> void: got[0] += 1 if texture != null else 0)
	for i in 200:
		if got[0] >= paths.size():
			break
		await process_frame
	check(got[0] == paths.size(), "todos os pedidos respondem: %d/%d" % [got[0], paths.size()])
	check(int(art.call("cached_count")) == 24, "LRU respeita o limite: %d" % int(art.call("cached_count")))
	# Falha: fundo neutro, sem erro.
	art.call("clear")
	art.set("test_source", out.path_join("vazio"))
	var failed: Control = card.call("make", id, 176.0)
	root.add_child(failed)
	await _frames()
	var empty := failed.find_child("Illustration", true, false) as TextureRect
	check(empty != null and empty.texture == null and failed.find_child("ArtPaper", true, false) != null, "falha fica no papel")
	failed.free()
	art.call("clear")
	art.set("test_remote", false)
