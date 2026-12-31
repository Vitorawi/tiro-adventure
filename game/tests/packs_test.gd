extends SceneTree
## Pacotes de arte sob demanda (autoload Packs, data/packs.json, tools/make_packs.gd, PackGate).
## Inclui a prova de verdade: gera os .pck e os monta num projeto vazio, onde essa arte não existe.

const PRESETS := "res://export_presets.cfg"

var failures: int = 0
var defs: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, context: String) -> void:
	if not ok:
		failures += 1
		push_error("Pacotes: " + context)


func _files(folder: String, into: PackedStringArray) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		_files(folder.path_join(sub), into)
	for file: String in dir.get_files():
		into.append(folder.path_join(file))


func _kept(def: Dictionary, path: String) -> bool:
	return def.get("keep", []).any(func(pattern: Variant) -> bool: return path.matchn(str(pattern)))


## Nome do pacote que leva a imagem ("" = fica no index.pck).
func _pack_of(path: String) -> String:
	for id: String in defs:
		for folder: String in defs[id].folders:
			if path.begins_with(folder + "/") and not _kept(defs[id], path):
				return id
	return ""


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	defs = JSON.parse_string(FileAccess.get_file_as_string("res://data/packs.json")).packs
	_check_definitions()
	_check_export_filter()
	_check_references()
	_check_menu_art()
	_check_ready()
	await _check_gate()
	_check_mount()
	print("packs_test: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)


func _check_definitions() -> void:
	check(JSON.parse_string(FileAccess.get_file_as_string("res://data/pack_files.json")) == {}, "pack_files.json versionado tem de ficar {}")
	for id: String in defs:
		var def: Dictionary = defs[id]
		check(str(def.get("name", "")) != "", id + ": sem nome")
		for folder: String in def.folders:
			check(DirAccess.dir_exists_absolute(folder), id + ": pasta não existe " + folder)
		check(ResourceLoader.exists(str(def.probe)), id + ": probe não existe")
		check(_pack_of(str(def.probe)) == id, id + ": probe fora do pacote")
		for pattern: String in def.get("keep", []):
			var all := PackedStringArray()
			for folder: String in def.folders:
				_files(folder, all)
			check(Array(all).any(func(path: String) -> bool: return path.matchn(pattern)), id + ": keep sem arquivo " + pattern)


## O export tira do principal exatamente o que vai nos pacotes (senão: arte duplicada ou arte que some).
func _check_export_filter() -> void:
	var presets := ConfigFile.new()
	check(presets.load(PRESETS) == OK, "export_presets.cfg ilegível")
	var patterns := PackedStringArray()
	for entry: String in str(presets.get_value("preset.0", "exclude_filter", "")).split(","):
		patterns.append(entry.strip_edges())
	var all := PackedStringArray()
	_files("res://assets", all)
	var wrong := PackedStringArray()
	for path: String in all:
		if not path.get_extension() in ["png", "webp"] or path.contains("/ui/album/"):
			continue
		var relative := path.trim_prefix("res://")
		var excluded := Array(patterns).any(func(pattern: String) -> bool: return relative.matchn(pattern))
		if excluded != (_pack_of(path) != ""):
			wrong.append(relative)
	check(wrong.is_empty(), "exclude_filter diverge de packs.json (rode tools/build_packs.py --sync-filter): " + ", ".join(wrong.slice(0, 8)))
	for keep: String in ["tests/*", "web/*"]:
		check(keep in patterns, "exclude_filter perdeu " + keep)


## `preload` ou `ext_resource` de arte de pacote faria o script nem carregar no jogo publicado.
func _check_references() -> void:
	var all := PackedStringArray()
	for folder: String in ["res://scripts", "res://scenes", "res://autoload", "res://assets"]:
		_files(folder, all)
	var regex := RegEx.create_from_string("preload\\(\\s*\"(res://[^\"]+)\"|ext_resource[^\\n]*path=\"(res://[^\"]+)\"")
	for path: String in all:
		if not path.get_extension() in ["gd", "tscn", "tres"]:
			continue
		for found: RegExMatch in regex.search_all(FileAccess.get_file_as_string(path)):
			var target := found.get_string(1) + found.get_string(2)
			check(_pack_of(target) == "", "%s carrega arte de pacote direto: %s" % [path, target])


## O que os menus do quintal desenham antes de baixar o pacote fica no principal.
func _check_menu_art() -> void:
	var ball: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/yard_ball.json"))
	var needed: Array[String] = []
	for entry: Dictionary in ball.challenge.list:
		needed.append("res://assets/sprites/ui/yard/ball/%s.png" % entry.icon)
	for skin: Variant in ball.skins:
		var id := str(skin.id) if skin is Dictionary else str(skin)
		needed.append("res://assets/sprites/ui/yard/ball/ball_%s.png" % id)
	for level: Dictionary in ball.levels:  # o caminho mostra o desenho do objetivo de cada fase
		if level.has("goal"):
			needed.append("res://assets/sprites/ui/yard/ball/%s.png" % level.goal.icon)
	var rain: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/yard_rain.json"))
	for skin: Variant in rain.skins:
		var id := str(skin.id) if skin is Dictionary else str(skin)
		needed.append("res://assets/sprites/ui/yard/rain/basket_%s.png" % id)
		needed.append("res://assets/sprites/ui/yard/rain/basket_%s_front.png" % id)
	needed.append_array(load("res://scripts/ui/bag_tiro.gd").call("paths"))  # o Tiro que aparece na Mochila
	for path: String in needed:
		check(ResourceLoader.exists(path) and _pack_of(path) == "", "menu precisa no principal: " + path)


func _check_ready() -> void:
	var packs: Node = root.get_node("Packs")
	check(packs.call("has_all", defs.keys()), "no projeto tudo tem de estar pronto")
	var gate: GDScript = load("res://scripts/ui/pack_gate.gd")
	var calls := [0]
	var before := root.get_child_count()
	gate.call("open", defs.keys(), func() -> void: calls[0] += 1)
	check(calls[0] == 1 and gate.call("current") == null and root.get_child_count() == before, "pronto: chama na hora, sem criar nó")


## Sem a arte e sem pacote publicado: cartão com falha, "Tentar de novo" e "Fechar" (que avisa quem pediu).
func _check_gate() -> void:
	var packs: Node = root.get_node("Packs")
	var gate: GDScript = load("res://scripts/ui/pack_gate.gd")
	(packs.get("_defs") as Dictionary)["_falta"] = {"name": "Teste", "probe": "res://nao_existe.png"}
	var calls := [0, 0]
	gate.call("open", ["_falta"], func() -> void: calls[0] += 1, func() -> void: calls[1] += 1)
	for i in 3:
		await process_frame
	var card: Node = gate.call("current")
	check(card != null, "falta arte: o cartão abre")
	if card == null:
		return
	check(card.find_child("PackRetry", true, false) != null, "falha mostra Tentar de novo")
	var frame := card.find_child("CardPanel", false, false) as Control
	check(frame != null and frame.size.y < 320.0, "o cartão é pequeno: %s" % str(frame.size if frame != null else null))
	var close := card.find_child("PackClose", true, false) as Button
	check(close != null, "falha mostra Fechar")
	if close != null:
		close.pressed.emit()
	check(gate.call("current") == null and calls[0] == 0 and calls[1] == 1, "Fechar desiste sem abrir o minijogo")
	(packs.get("_defs") as Dictionary).erase("_falta")


func _check_mount() -> void:
	var out := ProjectSettings.globalize_path("user://packs_test")
	var project := out.path_join("vazio")
	DirAccess.make_dir_recursive_absolute(project)
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"-s", "../tools/make_packs.gd", "--", "--out=" + out], output, true)
	check(code == 0, "make_packs falhou: " + str(output))
	if code != 0:
		return
	var jobs := {}
	var all := PackedStringArray()
	_files("res://assets/sprites/ui", all)
	for id: String in defs:
		jobs[out.path_join(id + ".pck")] = Array(all).filter(func(path: String) -> bool:
			return path.get_extension() in ["png", "webp"] and _pack_of(path) == id)
	var config := FileAccess.open(project.path_join("project.godot"), FileAccess.WRITE)
	config.store_string("config_version=5\n\n[application]\n\nconfig/name=\"packs\"\n")
	config.close()
	var list := FileAccess.open(project.path_join("jobs.json"), FileAccess.WRITE)
	list.store_string(JSON.stringify(jobs))
	list.close()
	var script := FileAccess.open(project.path_join("check.gd"), FileAccess.WRITE)
	script.store_string("""extends SceneTree
func _initialize() -> void:
	var jobs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://jobs.json"))
	var bad := 0
	for pack: String in jobs:
		var paths: Array = jobs[pack]
		if ResourceLoader.exists(paths[0]) or not ProjectSettings.load_resource_pack(pack, false):
			bad += 1
			continue
		for path: String in paths:
			var texture := load(path) as Texture2D
			if texture == null or texture.get_width() < 1:
				bad += 1
		print("montado %s: %d" % [pack.get_file(), paths.size()])
	quit(mini(bad, 1))
""")
	script.close()
	output.clear()
	code = OS.execute(OS.get_executable_path(), ["--headless", "--path", project, "-s", "res://check.gd"], output, true)
	check(code == 0 and str(output).count("montado") == defs.size(), "pacotes não montam num projeto sem a arte: " + str(output))
	for file: String in jobs:
		DirAccess.remove_absolute(file)
