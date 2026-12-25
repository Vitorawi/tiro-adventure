extends "res://tests/home_first_day_walk.gd"
## O começo do jogo em filme e em tempos: o mesmo jogador de `home_first_day_walk` (só toques), com cada coisa que aparece
## anotada (fala na faixa, botão de cuidado, aba, mãozinha, estrela, desenho do Tiro) e um quadro a cada `FRAME` s.
## NÃO é teste. Rodar SEM --headless; não grava o save pessoal.
##   & $env:GODOT_BIN --path game --resolution 390x844 -s res://tests/first_day_film.gd -- --film=ritmo_depois [--until=lais_farm]
## Sai em build/screenshots/<film>/ (q00001.jpg + quadros.csv com a hora de cada um) e `tempos.txt`.
## `tools/first_day_film.py` monta o vídeo.

const FRAME := 0.05

var film := ""
var until := ""
var _next := 0.0
var _quadros: PackedStringArray = []
var _tempos: PackedStringArray = []
var _count := 0
var _tasks: Array[int] = []
var _before: Dictionary = {}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--film=") and DisplayServer.get_name() != "headless":
			film = ProjectSettings.globalize_path("res://../build/screenshots/%s/" % arg.trim_prefix("--film="))
			DirAccess.make_dir_recursive_absolute(film)
			for file in DirAccess.get_files_at(film):
				DirAccess.remove_absolute(film + file)
		if arg.begins_with("--until="):
			until = arg.trim_prefix("--until=")
	super()
	read = 2.0  # nas páginas (dia e noite, crescimento) a pessoa lê cada fala com calma
	RenderingServer.frame_post_draw.connect(_capture)
	process_frame.connect(_watch)


func _capture() -> void:
	if film == "" or main == null or clock() < _next:
		return
	_next = clock() + FRAME
	_count += 1
	var image := root.get_texture().get_image()
	var path := film + "q%05d.jpg" % _count
	_quadros.append("%d;%.3f" % [_count, clock() - started])
	_tasks.append(WorkerThreadPool.add_task(func() -> void: image.save_jpg(path, 0.9)))


## O que está à vista agora, por nome.
func _seen_now() -> Dictionary:
	var now := {}
	var strip: Control = main.get("_hud").next_step
	now["faixa"] = str(strip.strip.get("_content").get("text", "")) if strip.is_visible_in_tree() else ""
	for tile_name: String in ["FoodButton", "Care_sponge", "Care_ball", "SleepButton", "MapTab", "HudAvatar", "ManualButton", "AlbumButton"]:
		var piece := node(tile_name)
		var there := piece != null and piece.is_visible_in_tree()
		if tile_name == "MapTab":
			there = there and not bool(main.call("tabs_hidden"))
		now[tile_name] = "sim" if there else ""
	var hand := ""
	for item: Node in get_nodes_in_group(&"guide_hands"):
		if (item as CanvasItem).is_visible_in_tree():
			hand = str(item.get("kind"))
	now["maozinha"] = hand
	var star := main.get("_hud").get("_star") as Control
	now["estrela"] = "voa" if star != null and star.visible else ""
	var ask := main.find_child("AskBubble", true, false)
	now["balao"] = str(ask.get("kind")) if ask != null else ""
	var pet := node("PetScreen")
	if pet != null:
		now["tiro"] = str(pet.get("_animator").get("_clip")) if pet.is_visible_in_tree() else "(outra aba)"
	return now


func _watch() -> void:
	if main == null or not is_instance_valid(main):
		return
	var now := _seen_now()
	for key: String in now:
		if str(now[key]) != str(_before.get(key, "")):
			_tempos.append("%7.2f  %-13s %s" % [clock() - started, key, now[key] if now[key] != "" else "-"])
	_before = now


func _arrived() -> bool:
	return super() or (until != "" and quest() == until)


func _finish(problem: String) -> void:
	RenderingServer.frame_post_draw.disconnect(_capture)
	process_frame.disconnect(_watch)
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	var out := film if film != "" else ProjectSettings.globalize_path("res://../build/")
	var file := FileAccess.open(out + "quadros.csv", FileAccess.WRITE)
	file.store_string("\n".join(_quadros))
	file = FileAccess.open(out + "tempos.txt", FileAccess.WRITE)
	file.store_string("\n".join(_tempos))
	print("\n".join(_tempos))
	print("FILME: %d quadros em %s" % [_count, out])
	super(problem)
