extends SceneTree
## Captura da bandeja do Bosque com o resto de uma coleta parcial esperando ("×3" na vaga).
## NÃO é teste. Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/partial_collect_shots.gd -- --out=partial_collect
## PNGs em build/screenshots/<out>/tray_<largura>x<altura>_<tela>.png. Não grava o save pessoal.

var state: Node
var main: Control
var folder := "res://../build/screenshots/partial_collect/"
var failures := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(400).timeout.connect(func() -> void: quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FALHOU: ", message)


func tray() -> Control:
	var current: Variant = (load("res://scripts/ui/action_tray.gd") as Script).get("current")
	if current is Control and is_instance_valid(current) and not bool((current as Control).get("closing")):
		return current as Control
	return null


func shot(shot_name: String, wait: float = 0.7) -> void:
	await create_timer(wait).timeout
	_hide_modals()
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "tray_%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])
	var current := tray()
	if current == null:
		_check(false, "[%s] sem bandeja aberta" % shot_name)
		return
	var box := current.get("_box") as Control
	var rect := box.get_global_rect()
	var screen := root.get_visible_rect().size
	var nav := main.find_child("TabBar", true, false) as Control
	print("[%s] bandeja %s tela %s abas y=%.0f" % [shot_name, rect, screen, nav.global_position.y])
	var first_id: String = str((current.call("entry_ids") as Array)[0]) if not (current.call("entry_ids") as Array).is_empty() else ""
	var tile := current.call("item_node", first_id) as Control if first_id != "" else null
	if tile:
		var cap := tile.find_child("Caption", true, false) as Control
		var lab := tile.find_child("CaptionLabel", true, false) as Label
		print("  tile %s caption %s rótulo %s texto '%s'" % [tile.get_global_rect(), cap.get_global_rect() if cap else "?", lab.get_global_rect() if lab else "?", lab.text if lab else ""])
	_check(rect.position.x >= 7.5 and rect.end.x <= screen.x - 7.5, "bandeja fora da folga de 8 px")
	_check(rect.position.y >= 119.0, "bandeja sob o HUD (y %.1f)" % rect.position.y)
	_check(rect.end.y <= nav.global_position.y + 1.0, "bandeja sobre as abas (fim %.1f)" % rect.end.y)
	for node_name: String in ["CloseTray", "SeeAll", "Cook", "Plus", "Minus", "QuantityMax", "BuyAnimals"]:
		var button := current.call("find_in_panel", node_name) as Control
		if button and button.is_visible_in_tree():
			var hit := button.get_global_rect()
			_check(hit.size.x >= 43.5 and hit.size.y >= 43.5, "%s menor que 44 (%s)" % [node_name, hit.size])


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])
	for hidden_name: String in ["Notice", "Toast", "MomentNotice"]:
		var extra := main.find_child(hidden_name, true, false) as CanvasItem
		if extra:
			extra.hide()
	var toast: Variant = main.get("_toast")
	if toast is Control:
		(toast as Control).hide()


func _fresh() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.set("coins", 5000)
	state.get("inventory").call("from_dict", {})


func _enter(world: String) -> Control:
	main.call("_on_world_requested", world, "")
	main.call("show_screen", &"map")
	await create_timer(0.8).timeout
	_hide_modals()
	var room := main.find_child("World_" + world, true, false) as Control
	room.call("_animate_objects")
	room.call("recenter")
	await create_timer(0.4).timeout
	return room


func _run() -> void:
	state = root.get_node("GameState")
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	Motion.reduced = true
	_fresh()
	# Duas buscas prontas no Bosque: a primeira rende 8 madeiras e só cabem 5; a segunda continua inteira.
	_check(state.call("start_next_gathering", "trees", "lane", "wood") == "", "primeira busca")
	_check(state.call("start_next_gathering", "trees", "lane", "wood") == "", "segunda busca")
	state.call("dev_finish_timers")
	state.get("progress").gathering["trees"][0]["rewards"] = {"items": {"wood": 8}}
	var inventory: Object = state.get("inventory")
	inventory.add("stone", int(state.call("storage_capacity", "warehouse")) - 5 - int(state.call("storage_used", "warehouse")))
	_check(state.call("collect_gathering", "trees", 0) == "", "coleta parcial")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	_hide_modals()
	var nature := await _enter("nature")
	nature.call("close_tray")
	nature.call("open_nature_tray", "trees")
	await create_timer(1.0).timeout
	_hide_modals()
	await shot("bosque_resto_esperando")
	var current := tray()
	var text := ""
	if current != null:
		for label: Node in (current.get("_box") as Control).find_children("*", "Label", true, false):
			if (label as Label).text.begins_with("×") and (label as Label).text != "×2":
				text = (label as Label).text
	print("legenda do resto: '%s'" % text)
	_check(text == "×3", "a vaga mostra quantas faltam pegar (×3), veio '%s'" % text)
	print("PARTIAL SHOTS: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
