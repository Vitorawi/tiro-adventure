extends SceneTree
## Captura do cartão "Fim do capítulo!" do capítulo 12 (o da Praça), com o próximo passo de Passear junto. FAIL se a janela toda
## precisar rolar (estrela ou botão cortados) ou se o destino/botão saírem errados.
## godot --path game --resolution 360x780 -s res://tests/chapter_fit_shots.gd -- --out=chapter_fit

var state: Node
var main: Node
var failures := 0
var out := "chapter_fit"


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", message)


func _round(route: String) -> void:
	state.get("dog").needs["energy"] = 100.0
	var plan: Dictionary = state.call("start_leash_walk", route)
	check(not plan.has("error"), "começa " + route + ": " + str(plan.get("error", "")))
	state.set("test_time", float(state.get("test_time")) + 55.0)
	var rules: GDScript = load("res://scripts/state/leash_rules.gd")
	state.call("leash_walk_finish", str(plan.id), rules.call("report_for", plan, root.get_node("Database").get("leash"), "none", 55.0))


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	state.set("test_time", 1791957600.0)
	state.call("dev_start_teething")
	state.call("grow")
	state.call("claim_quest", "growth_3_teething")
	state.call("deliver_growth", "first_leash")
	state.call("finish_leash_training")
	state.call("talk_to", "nina")
	_round("park_loop")
	check(state.get("progress").call("current_main_quest") == "park_goal", "próximo passo é o Para crescer")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	var celebration: CanvasLayer = main.get("_celebration")
	var cases := {"a_duas": ["feature:daily", "walk:flower_street"], "b_nenhuma": [], "c_seis": ["world:farm", "world:village", "world:house", "npc:nina", "place:farm/orchard", "feature:bag"]}
	for id: String in cases:
		var news: Array[String] = []
		news.assign(cases[id])
		celebration.call("show_chapter", 12, news)
		await create_timer(1.6).timeout
		var card: Node = celebration.find_child("CardPanel", true, false)
		var overflow: Node = card.find_child("ModalOverflow", true, false)
		check(overflow == null, "%s: a janela toda rola (estrela/botões cortados)" % id)
		var grid := card.find_child("ChapterUnlocks", true, false) as Control
		if grid != null:
			var view := (grid.get_parent() as Control).get_global_rect().grow(1.0)
			var first := grid.get_child(0) as Control
			check(view.encloses(first.get_global_rect()), "%s: primeira linha de novidades inteira (%s em %s)" % [id, first.get_global_rect(), view])
		var column := (card.find_child("Stage", true, false) as Control).get_parent()
		print(id, " limite ", load("res://scripts/ui/frame_card.gd").call("max_content"), " ", column.get_children().map(func(c: Control) -> String: return "%s=%d" % [c.name, c.size.y]))
		var area: Rect2 = (card.find_child("Body", true, false) as Control).get_global_rect().grow(1.0)
		for part: String in ["Stage", "NextStepCard", "Primary", "Ghost"]:
			var node := card.find_child(part, true, false) as Control
			check(node != null and area.encloses(node.get_global_rect()), "%s: %s inteiro na janela (%s em %s)" % [id, part, node.get_global_rect() if node else Rect2(), area])
		var primary := card.find_child("Primary", true, false)
		var texts: Array = card.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
		check("Ir para Praça" in texts or (primary is Button and primary.text == "Ir para Praça"), "%s: botão Ir para Praça: %s" % [id, texts])
		check((card.find_child("QuestDestination", true, false) as Label).text == "Praça", id + ": destino é a Praça")
		var dir := ProjectSettings.globalize_path("res://").path_join("../build/screenshots/" + out)
		DirAccess.make_dir_recursive_absolute(dir)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(dir.path_join("%dx%d_%s.png" % [root.size.x, root.size.y, id]))
		celebration.hide()
		await create_timer(0.3).timeout
	print("CHAPTER FIT SHOTS: ", "OK" if failures == 0 else "%d FAIL" % failures)
	quit(0 if failures == 0 else 1)
