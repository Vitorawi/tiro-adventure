extends SceneTree
## Grava um `.pck` por pacote de `data/packs.json` (arte dos minijogos, baixada sob demanda pelo autoload `Packs`).
## Cada imagem entra como o export a gravaria: o arquivo importado (`res://.godot/imported/*.ctex`) e o remap
## `<imagem>.import` só com a seção [remap]. Precisa do projeto já importado.
##   godot --headless --path game -s ../tools/make_packs.gd -- --out=<pasta absoluta>
## Chamado por `tools/build_packs.py`, que dá o nome final (com hash) e copia para a saída Web.

const DEFS := "res://data/packs.json"

var _failed := false


func _initialize() -> void:
	var out := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=").replace("\\", "/")
	if out == "":
		_fail("Uso: -- --out=<pasta>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var defs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DEFS))
	for id: String in defs.packs:
		_pack(id, defs.packs[id], out)
	quit(1 if _failed else 0)


func _fail(text: String) -> void:
	_failed = true
	printerr("make_packs: " + text)


## Imagens de `folder` (e subpastas) que vão para o pacote: tudo, menos o que `keep` deixa no principal.
func _images(folder: String, keep: Array, into: PackedStringArray) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		_fail("pasta não existe: " + folder)
		return
	for sub: String in dir.get_directories():
		_images(folder.path_join(sub), keep, into)
	for file: String in dir.get_files():
		if file.ends_with(".import"):
			continue
		if not file.get_extension() in ["png", "webp"]:
			_fail("arquivo que não é imagem na pasta de um pacote: " + folder.path_join(file))
			continue
		var path := folder.path_join(file)
		if not keep.any(func(pattern: Variant) -> bool: return path.matchn(str(pattern))):
			into.append(path)


func _pack(id: String, def: Dictionary, out: String) -> void:
	var files := PackedStringArray()
	for folder: Variant in def.folders:
		_images(str(folder), def.get("keep", []), files)
	files.sort()  # mesma ordem em toda máquina: o hash (nome do arquivo) só muda quando a arte muda
	var packer := PCKPacker.new()
	var target := out.path_join(id + ".pck")
	if packer.pck_start(target) != OK:
		_fail("não abriu " + target)
		return
	var temps := PackedStringArray()
	for path: String in files:
		var source := ConfigFile.new()
		if source.load(path + ".import") != OK:
			_fail("sem .import: " + path)
			continue
		var imported := str(source.get_value("remap", "path", ""))
		if imported == "" or not FileAccess.file_exists(imported):
			_fail("arquivo importado não existe (rode --import): " + path)
			continue
		var remap := ConfigFile.new()
		for key: String in source.get_section_keys("remap"):
			remap.set_value("remap", key, source.get_value("remap", key))
		var temp := out.path_join("%s_%d.import.tmp" % [id, temps.size()])
		remap.save(temp)
		temps.append(temp)
		if packer.add_file(path + ".import", temp) != OK or packer.add_file(imported, ProjectSettings.globalize_path(imported)) != OK:
			_fail("não entrou no pacote: " + path)
	if packer.flush() != OK:
		_fail("não gravou " + target)
	for temp: String in temps:
		DirAccess.remove_absolute(temp)
	print("make_packs: %s = %d imagens" % [id, temps.size()])
