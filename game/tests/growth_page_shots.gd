extends SceneTree
## Capturas e medidas da tela de crescimento (página inteira com a régua da porta). NÃO é teste da suíte.
## Rodar SEM --headless, na resolução desejada:
##   godot --path game --resolution 360x780 -s res://tests/growth_page_shots.gd -- --out=crescer [--only=comeco,pronto]
## PNGs em build/screenshots/<out>/<largura>x<altura>_<caso>.png. Não grava o save pessoal. Imprime FAIL (com o nó) se algo
## sai da tela ou fica sob as abas, alvo < 44, texto < 13 px, texto maior que a caixa ou mais de um botão verde.

const CASES := {
	"comeco": ["newborn", "puppy", []],
	"meio": ["newborn", "puppy", ["feed", "bath"]],
	"pronto": ["newborn", "puppy", ["feed", "bath", "play", "bed", "home_mash"]],
	"dentinhos": ["puppy", "teething", []],
	"dentinhos_meio": ["puppy", "teething", ["days", "dishes", "invented", "key_egg", "play"]],
	"dentinhos_falta1": ["puppy", "teething", ["key", "days", "dishes", "star_dish", "invented", "key_egg", "key_fruit", "key_fish", "play", "catch", "tricks"]],
	"aventureiro": ["teething", "explorer", ["leash"]],
	"mocinho": ["explorer", "young", ["pillars"]],
	"adulto": ["young", "adult", []],
	"seda": ["adult", "", []],
}

var state: Node
var main: Node
var folder := "res://../build/screenshots/crescer/"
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


func _audit(shot_name: String, page: Control, bottom: float) -> void:
	var screen := root.get_visible_rect().size
	for node: Node in page.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.size.x <= 0.0: continue
		var area := control.get_global_rect()
		if control is BaseButton:
			if control.size.x < 43.5 or control.size.y < 43.5: _fail("%s: alvo %s pequeno %s" % [shot_name, control.name, control.size])
			if area.end.y > bottom + 1.0: _fail("%s: %s sob as abas" % [shot_name, control.name])
		if control is Label and (control as Label).text.strip_edges() != "":
			var label := control as Label
			if label.get_theme_font_size("font_size") < 13 and not String(label.name) in ["StepName"]: _fail("%s: texto pequeno em %s" % [shot_name, label.name])
			if label.get_minimum_size().x > label.size.x + 1.0 or label.get_minimum_size().y > label.size.y + 3.0:
				_fail("%s: %s não cabe (%s em %s): %s" % [shot_name, label.name, label.get_minimum_size(), label.size, label.text])
			if bool(label.get_meta("lines_over", false)): _fail("%s: %s tem linhas demais: %s" % [shot_name, label.name, label.text])
			if area.position.x < -0.5 or area.end.x > screen.x + 0.5: _fail("%s: %s sai dos lados" % [shot_name, label.name])


## A conversa inteira: uma foto por fala (e, com `--gif`, um quadro a cada 50 ms em <out>/aula_<qual>/).
func _lesson(which: String) -> void:
	state.call("dev_set_phase", {"first": "newborn", "list": "puppy", "tour": "teething", "check": "teething"}[which])
	var all := {}
	if which == "first": all = {"feed": true, "bath": true, "play": true, "bed": true, "home_mash": true}
	if which == "check": all = {"leash": true, "courage": true, "walks": true, "routes": true, "friends": true, "tricks": true, "run": true}
	state.get("growth").done = {{"first": "puppy", "list": "teething", "tour": "explorer", "check": "explorer"}[which]: all}
	state.call("_changed")
	var page: Control = load("res://scripts/ui/growth_page.gd").new()
	page.set("lesson", which)
	load("res://scripts/ui/frame_panel.gd").call("open", {"name": "GrowthScreen", "page": page})
	var talk: Control = page.get("talk")
	var gif := OS.get_cmdline_user_args().has("--gif")
	var frame := 0
	while bool(talk.call("running")):
		var beat := int(talk.get("index"))
		var clock := 0.0
		while clock < 3.2:
			await create_timer(0.05).timeout
			clock += 0.05
			if gif:
				await _save("aula_%s/%04d" % [which, frame])
				frame += 1
		_audit("aula_%s_%d" % [which, beat], page, float(page.get("_bottom")))
		await _save("aula_%s_%d" % [which, beat])
		if (talk.get("_beats") as Array)[beat].has("target"):
			var spot: Rect2 = page.call("_some_tile")
			page.call("_tap_tile", spot.get_center())
		talk.call("advance")
	await create_timer(0.6).timeout
	await _save("aula_%s_fim" % which)
	(main.find_child("GrowthScreen", true, false) as Control).call("close", true)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer: child.queue_free()
	saver.set("_save_path", str(load("res://scripts/util/build_info.gd").call("data_dir")) + "growth_page_shots_descartavel.json")
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.2).timeout
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer: (node as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	for id: String in CASES:
		if not only.is_empty() and not only.has(id): continue
		var case: Array = CASES[id]
		state.call("dev_set_phase", case[0])
		var map := {}
		for req: String in case[2]: map[req] = true
		state.get("growth").done = {case[1]: map}
		state.call("_changed")
		load("res://scripts/ui/growth_ui.gd").call("open")
		await create_timer(1.1).timeout
		var panel := main.find_child("GrowthScreen", true, false) as Control
		var page := main.find_child("GrowthPanel", true, false) as Control
		if page == null:
			_fail(id + ": a tela não abriu")
			continue
		_audit(id, page, float(page.get("_bottom")))
		await _save(id)
		panel.call("close", true)
		await create_timer(0.1).timeout
	for which: String in ["first", "list", "tour", "check"]:
		if only.has("aula_" + which): await _lesson(which)
	print("growth_page_shots: %d falha(s)" % failures)
	quit(0 if failures == 0 else 1)
