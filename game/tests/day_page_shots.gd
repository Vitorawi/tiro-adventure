extends SceneTree
## Capturas e medidas da tela Dia e noite. NÃO é teste da suíte. Rodar SEM --headless, na resolução desejada:
##   godot --path game --resolution 360x780 -s res://tests/day_page_shots.gd -- --out=dia_noite [--only=manha,aula_dia] [--gif]
## PNGs em build/screenshots/<out>/<largura>x<altura>_<caso>.png. Não grava o save pessoal. Imprime FAIL (com o nó) se algo
## sai da tela, fica sob as abas, alvo < 44, texto < 13 px ou texto maior que a caixa.

const CASES := ["manha", "dia_feito", "noite", "completo", "guardado", "passou", "madrugada", "chegada"]

var state: Node
var main: Node
var folder := "res://../build/screenshots/dia_noite/"
var only: PackedStringArray = []
var failures := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
		if arg.begins_with("--only="): only = arg.trim_prefix("--only=").split(",")
	_run.call_deferred()
	create_timer(120).timeout.connect(func() -> void: quit(1))


func _fail(message: String) -> void:
	failures += 1
	print("  FAIL: ", message)


func _save(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	var image := root.get_texture().get_image()
	var file := path + ("%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name] if not shot_name.contains("/") else shot_name + ".png")
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	image.save_png(file)


func _audit(shot_name: String, page: Control) -> void:
	var screen := root.get_visible_rect().size
	for node: Node in page.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.size.x <= 0.0: continue
		var area := control.get_global_rect()
		if control is BaseButton:
			if control.size.x < 43.5 or control.size.y < 43.5: _fail("%s: alvo %s pequeno %s" % [shot_name, control.name, control.size])
			if area.end.y > float(page.get("_bottom")) + 1.0: _fail("%s: %s sob as abas" % [shot_name, control.name])
		if control is Label and (control as Label).text.strip_edges() != "":
			var label := control as Label
			if label.get_theme_font_size("font_size") < 13: _fail("%s: texto pequeno em %s" % [shot_name, label.name])
			if label.get_minimum_size().x > label.size.x + 1.0 or label.get_minimum_size().y > label.size.y + 3.0:
				_fail("%s: %s não cabe (%s em %s): %s" % [shot_name, label.name, label.get_minimum_size(), label.size, label.text])
			if bool(label.get_meta("lines_over", false)): _fail("%s: %s tem linhas demais: %s" % [shot_name, label.name, label.text])
			if area.position.x < -0.5 or area.end.x > screen.x + 0.5: _fail("%s: %s sai dos lados" % [shot_name, label.name])


func _at(day: int, hour: int) -> void:
	state.call("dev_week_goto", day)
	state.call("dev_week_hour", hour)
	state.call("update_week")


func _hide_cards() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer: (layer as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


func _wants(id: String) -> bool:
	return only.is_empty() or only.has(id)


func _open(id: String) -> void:
	if not _wants(id): return
	_hide_cards()
	load("res://scripts/ui/meal_ui.gd").call("open_today")
	await create_timer(1.3).timeout
	var page := main.find_child("TodayPanel", true, false) as Control
	if page == null:
		_fail(id + ": a tela não abriu")
		return
	_audit(id, page)
	await _save(id)
	(main.find_child("TodayScreen", true, false) as Control).call("close", true)
	await create_timer(0.1).timeout


## A aula inteira: uma foto por fala (e, com `--gif`, um quadro a cada 50 ms em <out>/<id>/).
func _lesson(id: String, which: String) -> void:
	if not only.has(id): return
	_hide_cards()
	var page: Control = load("res://scripts/ui/day_page.gd").new()
	page.set("lesson", which)
	load("res://scripts/ui/frame_panel.gd").call("open", {"name": "TodayScreen", "page": page})
	var talk: Control = page.get("talk")
	var gif := OS.get_cmdline_user_args().has("--gif")
	var frame := 0
	while bool(talk.call("running")):
		var beat := int(talk.get("index"))
		var clock := 0.0
		while clock < 3.0:
			await create_timer(0.05).timeout
			clock += 0.05
			if gif:
				await _save("%s/%04d" % [id, frame])
				frame += 1
		_audit("%s_%d" % [id, beat], page)
		await _save("%s_%d" % [id, beat])
		talk.call("advance")
	await create_timer(0.3).timeout


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer: child.queue_free()
	saver.set("_save_path", str(load("res://scripts/util/build_info.gd").call("data_dir")) + "day_page_descartavel.json")
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.get("progress").seen["snack_note"] = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.2).timeout
	_hide_cards()
	var inventory: Object = state.get("inventory")
	for id: String in ["puppy_mash", "fish_mash"]: inventory.call("add", id, 14)
	_at(1, 12)
	state.call("feed", "puppy_mash")
	await _open("chegada")
	await _lesson("aula_dia", "first")
	state.call("dev_set_phase", "puppy")
	state.call("finish_food_lesson")
	_at(4, 9)
	await _open("manha")
	state.call("feed", "puppy_mash")
	_at(4, 12)
	await _open("dia_feito")
	await _lesson("aula_rever", "again")
	_at(4, 18)
	await _open("noite")
	state.call("feed", "fish_mash")
	await create_timer(0.3).timeout
	await _open("completo")
	_at(5, 10)
	state.call("feed", "fish_mash")
	state.call("store_meal", "puppy_mash")
	await _open("guardado")
	_at(7, 19)
	await _open("passou")
	state.call("_dev_lake", "lake_stars", 18)
	_at(8, 12)
	state.get("progress").stats["well_fed_day"] = 1  # perdeu dois dias
	state.get("growth").done = {}
	await _open("trocar")
	if _wants("trocando"):
		_hide_cards()
		load("res://scripts/ui/meal_ui.gd").call("open_today")
		await create_timer(1.3).timeout
		var button := main.find_child("TradePaw", true, false) as Button
		if button == null:
			_fail("trocando: sem o botão: %s, estrelas %d, patinhas %s" % [state.call("star_paw_error"), state.call("stars_to_trade"), state.get("progress").stats.get("well_fed_day")])
		else:
			button.pressed.emit()
			await create_timer(0.4).timeout
			await _save("trocando")
			(main.find_child("ConfirmTrade", true, false) as Button).pressed.emit()
			await create_timer(0.7).timeout
			await _save("trocou")
		(main.find_child("TodayScreen", true, false) as Control).call("close", true)
	_at(9, 3)
	await _open("madrugada")
	print("day_page_shots: %d falha(s)" % failures)
	quit(0 if failures == 0 else 1)
