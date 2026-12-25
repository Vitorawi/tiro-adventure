extends SceneTree
## Fotos dos painéis da lagoa (folha das ajudas, HUD, cartões do fim e a vovó). NÃO é teste.
##   godot --path game --resolution 390x844 -s res://tests/lake_cards_film.gd -- [--so=helps,hud,pegou,escapou,vovo] [--calma]
## `--so` filtra pelo começo do nome. Sai em build/film/cards_<largura>x<altura>_<nome>.png.

const OUT := "res://../build/film/"

var only := PackedStringArray()
var state: Node
var game: Control
var tag := ""


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--so="):
			only = arg.substr(5).split(",")
		elif arg == "--calma":
			tag = "_calma"
	_run.call_deferred()


func _want(name: String) -> bool:
	if only.is_empty():
		return true
	for prefix in only:
		if name.begins_with(prefix):
			return true
	return false


func _any(names: Array) -> bool:
	return names.any(func(n: String) -> bool: return _want(n))


func _run() -> void:
	await process_frame
	state = root.get_node("GameState")
	(load("res://scripts/ui/motion.gd") as GDScript).set("reduced", tag != "")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	state.call("dev_lake_ready", 5, "angler_rod", "bait_worm", "")
	game = (load("res://scripts/ui/lake_game.gd") as GDScript).call("open", root, {"manual": true})
	await process_frame
	game.call("advance", 0.3)
	await _huds()
	await _helps()
	await _cards()
	await _granny()
	quit()


func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(OUT + "cards_%dx%d%s_%s.png" % [root.size.x, root.size.y, tag, name])
	root.get_texture().get_image().save_png(path)
	print("FOTO ", path)


func _huds() -> void:
	if not _any(["hud_desafio", "hud_feito", "hud_lenda"]):
		return
	var hud: Object = game.get("hud")
	state.call("lake_challenge")
	var saved: Dictionary = state.get("fishing").challenge
	for kind: String in ["species", "fish"]:
		if _want("hud_desafio"):
			saved.kind = kind
			saved.have = 1
			saved.done = false
			hud.call("refresh")
			game.call("advance", 0.3)
			await _shot("hud_desafio_" + kind)
	if _want("hud_feito"):
		saved.done = true
		hud.call("refresh")
		game.call("advance", 0.1)
		await _shot("hud_feito")
	saved.done = false
	if _want("hud_lenda"):
		game.get("run").plan.legend = "legend_vovo"
		hud.set("_run", null)
		game.call("advance", 0.1)
		await _shot("hud_lenda")
		game.get("run").plan.legend = ""
		hud.set("_run", null)


func _sheet(name: String, clocks: Array) -> void:
	game.call("open_helps")
	var sheet: Control = game.get("helps")
	sheet.set_process(false)
	sheet.set("_rise", 1.0)
	sheet.call("_place")
	if name.begins_with("helps_boias"):
		sheet.call("_switch", "float")
	for i in clocks.size():
		sheet.set("clock", clocks[i])
		for demo: Control in sheet.get("_demos"):
			demo.queue_redraw()
		await _shot(name + ("" if i == 0 else "_b"))
	game.call("close_helps")


func _helps() -> void:
	if not _any(["helps_nenhuma", "helps_escolhida", "helps_faltando", "helps_boias", "helps_titulo"]):
		return
	var all := ["float", "sinker", "tiny_hook", "glow", "swivel", "steel_line"]
	var fishing: Object = state.get("fishing")
	fishing.pieces.assign(all)
	if _want("helps_nenhuma"):
		state.call("choose_piece", "")
		game.get("run").call("set_help", "")
		await _sheet("helps_nenhuma", [0.9, 2.9])
	if _want("helps_escolhida"):
		game.call("pick_help", "float")
		await _sheet("helps_escolhida", [2.2, 1.5])
	if _want("helps_faltando"):
		fishing.pieces.assign(["float", "tiny_hook"])
		game.call("pick_help", "")
		await _sheet("helps_faltando", [3.0])
		fishing.pieces.assign(all)
	if _want("helps_boias"):
		await _sheet("helps_boias", [0.0])
	if _want("helps_titulo"):
		# Sem segunda boia: sem abas, com o título.
		var xp: int = fishing.xp
		fishing.xp = 0
		state.call("choose_piece", "")
		game.get("run").call("set_help", "")
		await _sheet("helps_titulo", [3.0])
		fishing.xp = xp


func _outcome(extra: Dictionary) -> Dictionary:
	var out := {"caught": true, "fish": "fish_tambaqui", "legend": false, "cm": 48.5, "class": "medium", "class_index": 1, "qty": 1, "perfect": false,
			"paws": 2, "knots_lost": 1, "first": false, "record": false, "previous_cm": 52.0, "xp": 14, "level": 5, "level_up": false, "streak": 0,
			"bubbles": 0, "items": {}, "chest": {}, "coins": 6, "full": "", "reason": "", "why": "", "help": "", "piece": "",
			"challenge": {}, "almanac": [], "new_floats": []}
	out.merge(extra, true)
	return out


func _card(name: String, extra: Dictionary) -> void:
	if not _want(name):
		return
	game.set("outcome", _outcome(extra))
	game.call("_show_card")
	game.call("advance", 2.0)
	await _shot(name)


func _cards() -> void:
	await _card("pegou_comum", {})
	await _card("pegou_recorde", {"record": true, "cm": 61.5, "streak": 3, "paws": 3, "perfect": true})
	await _card("pegou_gigante", {"class": "giant", "class_index": 3, "qty": 2, "cm": 79.0, "record": true, "streak": 12,
			"challenge": {"done_now": true}, "coins": 16})
	await _card("pegou_novo", {"first": true, "fish": "fish_lambari", "cm": 11.0, "previous_cm": 0.0})
	await _card("pegou_cheia", {"full": "fridge"})
	await _card("pegou_lenda", {"legend": true, "fish": "legend_vovo", "cm": 190.0, "first": true, "paws": 3, "coins": 100, "xp": 60})
	var helps := {"off": "swivel", "edge": "swivel", "red": "glow", "free": "steel_line", "idle": "swivel", "golden": ""}
	for why: String in helps:
		await _card("escapou_" + why, {"caught": false, "why": why, "help": helps[why], "xp": 2, "coins": 0, "paws": 0,
				"fish": "fish_golden" if why == "golden" else "fish_tambaqui"})
	await _card("escapou_semajuda", {"caught": false, "why": "free", "xp": 2, "coins": 0, "paws": 0, "fish": "fish_lambari"})
	await _card("escapou_lenda", {"caught": false, "why": "idle", "help": "swivel", "xp": 2, "legend": true, "fish": "legend_relampago"})
	game.call("_close_card")


func _granny() -> void:
	if not _any(["vovo_balao", "vovo_cartao"]):
		return
	state.get("fishing").tutorial["done"] = false
	game.call("new_round")
	game.call("advance", 1.0)
	if _want("vovo_balao"):
		await _shot("vovo_balao")
	await _card("vovo_cartao", {"first": true, "fish": "fish_lambari", "cm": 9.0, "previous_cm": 0.0})
