extends SceneTree
## Capturas e MEDIDAS do Álbum v2 (grade `AlbumPanel` + carta `CardViewer` com Melhorar/Tentar a sorte). NÃO é teste da suíte,
## mas imprime FAIL e sai com 1 se algo sair da tela, ficar sob o HUD/abas, < 44 px, ter texto < 12 px ou cortado. SEM --headless:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/album_v2_shots.gd -- --out=album_v2
## PNGs em build/screenshots/<out>/album_<largura>x<altura>_<caso>.png. Não grava o save pessoal.

var state: Node
var main: Control
var folder := "res://../build/screenshots/album_v2/"
var failures := 0
var current := ""


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(600).timeout.connect(func() -> void: quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: [%s] %s" % [current, message])


func _pause(seconds: float = 0.3) -> void:
	await create_timer(seconds).timeout


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])
	var queue: Variant = main.get("_photo_queue")
	if queue is Array:
		(queue as Array).clear()
	for hidden_name: String in ["Notice", "Toast", "MomentNotice"]:
		var extra := main.find_child(hidden_name, true, false) as CanvasItem
		if extra:
			extra.hide()


func _node(id: String) -> Control:
	for scope: Control in [_viewer(), _album()]:
		if scope != null:
			var found := scope.find_child(id, true, false) as Control
			if found != null:
				return found
	return main.find_child(id, true, false) as Control


func _click(point: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(event, true)
	await _pause(0.4)


func _touch(id: String) -> void:
	var control := _node(id)
	_check(control != null and control.is_visible_in_tree(), "controle %s existe" % id)
	if control == null:
		return
	var holder := control.get_parent()
	while holder != null and not (holder is CookScroll):
		holder = holder.get_parent()
	if holder != null:
		var scroll := holder as CookScroll
		var local := control.get_global_rect().position - scroll.content.get_global_rect().position
		scroll.scroll_to_show(Rect2(local, control.size), false)
		await _pause(0.15)
	await _click(control.get_global_rect().get_center())


func _setup() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_set_phase", "teething")
	state.call("_mark_all_seen")
	state.call("dev_reset_album")
	state.call("dev_add_coins", 900)
	var items := {"wood": 12, "stone": 8, "plank": 5, "copper": 3, "fiber": 6, "crystal": 1}
	state.get("inventory").call("from_dict", items)
	state.call("dev_take_photo", "h_arrival", 1)
	state.call("dev_take_photo", "h_first_night", 2)
	state.call("dev_take_photo", "h_growth_puppy", 3)
	state.call("dev_take_photo", "h_first_walk", 1)
	state.call("dev_seal_photo", "h_first_trick")
	state.call("dev_seal_photo", "h_first_walk")
	state.get("album").tutorial = {"step": 6, "done": true, "more_step": 6, "more_done": true}


func _grect(control: Control) -> Rect2:
	return control.get_global_rect()


func _on_clip(control: Control, scope: Node) -> bool:
	var rect := _grect(control)
	var walker: Node = control.get_parent()
	while walker != null and walker != scope:
		if walker is CookScroll and not _grect(walker as CookScroll).grow(1.0).encloses(rect):
			return false
		walker = walker.get_parent()
	return rect.size.x > 0.0


## Medidas comuns a qualquer tela do álbum: dentro da tela, fora do HUD e da tábua de abas, alvos de 44, textos >= 12 e sem corte.
func _measure(label: String, scope: Control) -> void:
	current = label
	if scope == null:
		_check(false, "tela %s não existe" % label)
		return
	var screen := root.get_visible_rect().size
	var tabs := main.find_child("TabBarArt", true, false) as Control
	var tabs_top := _grect(tabs).position.y if tabs != null and tabs.is_visible_in_tree() else screen.y - 84.0
	var hud_h := float((load("res://scripts/ui/hud.gd") as GDScript).get_script_constant_map()["HEIGHT"])
	var pill := main.find_child("MapButton", true, false) as Control
	_check(pill == null or not pill.is_visible_in_tree(), "pílula do mundo some com o álbum")
	for node: Node in scope.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or not _on_clip(control, scope) or control.modulate.a < 0.05:
			continue
		var rect := _grect(control)
		if rect.size.x < 1.0 or rect.size.y < 1.0:
			continue
		if control.name in ["Art", "Backdrop", "Frame"] or control is ColorRect and control.name.begins_with("Dim"):
			continue
		if rect.end.y > tabs_top + 0.5 and not control.name in ["AlbumCatcher", "SheetDim", "CardBoard"] and not (control.get_parent() != null and control.get_parent().name == "Album"):
			if control.mouse_filter == Control.MOUSE_FILTER_STOP and not control is Label:
				_check(false, "%s passa sob a barra de abas (%.1f > %.1f)" % [control.name, rect.end.y, tabs_top])
		if control is Button and (control as Button).visible:
			if rect.size.x < 43.5 or rect.size.y < 43.5:
				_check(false, "alvo %s mede %s" % [control.name, rect.size])
			if rect.position.y < hud_h - 40.0 and not control.name in ["CloseViewer", "CloseButton"]:
				_check(false, "botão %s sob o HUD %s" % [control.name, rect])
		var text := control as Label
		if text != null and text.text != "":
			var font := text.get_theme_font("font")
			var px := text.get_theme_font_size("font_size")
			var wraps := text.autowrap_mode != TextServer.AUTOWRAP_OFF
			var size_box := font.get_multiline_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, text.size.x if wraps else -1.0, px)
			if size_box.y > text.size.y + 1.0 or size_box.x > text.size.x + 1.0:
				_check(false, "texto estoura a caixa: '%s' (%.1fx%.1f em %.1fx%.1f, fonte %d)" % [text.text, size_box.x, size_box.y, text.size.x, text.size.y, px])
			if px < 12:
				_check(false, "texto pequeno (%d px): '%s' (%s)" % [px, text.text, text.name])
			if rect.position.x < -0.5 or rect.end.x > screen.x + 0.5:
				_check(false, "texto '%s' fora da tela" % text.text)
	print("  %s: ok (%d falhas até agora)" % [label, failures])


func _shot(name_: String, scope: Control = null) -> void:
	_hide_modals()
	await _pause(0.25)
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "album_%dx%d_%s.png" % [image.get_width(), image.get_height(), name_])
	_measure(name_, scope)


func _album() -> Control:
	return main.find_child("AlbumScreen", true, false) as Control


func _viewer() -> Control:
	return main.find_child("CardViewer", true, false) as Control


func _open_album(section: String = "") -> void:
	main.call("show_screen", &"pet")
	await _pause(0.2)
	(load("res://scripts/ui/album_screen.gd") as GDScript).call("open", section)
	await _pause(0.5)
	_hide_modals()


func _close_all() -> void:
	var viewer := _viewer()
	if viewer != null:
		viewer.call("close")
	(load("res://scripts/ui/album_panel.gd") as GDScript).call("close_current", true)
	await _pause(0.4)


func _open_card(id: String) -> void:
	(load("res://scripts/ui/album_view.gd") as GDScript).call("open_photo", id)
	await _pause(0.6)
	_hide_modals()


func _run() -> void:
	state = root.get_node("GameState")
	var saver := root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	(load("res://scripts/ui/motion.gd") as GDScript).set("reduced", true)
	_setup()
	main = load("res://scenes/main/main.tscn").instantiate() as Control
	root.add_child(main)
	await _pause(1.0)
	_hide_modals()
	for lesson: Dictionary in root.get_node("Database").get("week_tutorials"):
		var data: Dictionary = state.get("week").tutorial.get(lesson.id, {})
		data["done"] = true
		state.get("week").tutorial[lesson.id] = data
	# Grade
	await _open_album()
	await _shot("01_grade_todas", _album())
	var sections: Array = root.get_node("Database").call("album_sections")
	await _touch("NotebookTab_" + str(sections[0].id))
	await _shot("02_secao", _album())
	for node: Node in _album().find_children("HintMark", "Control", true, false):
		if (node as Control).is_visible_in_tree():
			await _click(_grect(node as Control).get_center())
			break
	await _shot("03_dica", _album())
	await _close_all()
	# Carta: Melhorar e Tentar a sorte
	await _open_album()
	await _open_card("h_arrival")
	await _shot("04_carta_comum", _viewer())
	await _touch("UpgradeButton")
	await _shot("05_confirmar_melhoria", _viewer())
	await _touch("ConfirmBack")
	await _shot("06_voltar", _viewer())
	await _touch("RerollButton")
	await _shot("07_tentou_a_sorte", _viewer())
	await _close_all()
	state.call("dev_add_coins", -2000)
	state.get("inventory").call("from_dict", {})
	await _open_album()
	await _open_card("h_first_night")
	await _shot("08_sem_recursos", _viewer())
	await _close_all()
	state.call("dev_add_coins", 5000)
	state.get("inventory").call("from_dict", {"wood": 12, "stone": 8, "plank": 5, "copper": 3, "fiber": 6, "crystal": 3, "hardwood": 3, "fabric": 2})
	for level in [1, 2, 3, 4]:
		state.call("dev_take_photo", "h_first_trick", level)
	await _open_album()
	await _open_card("h_first_trick")
	await _shot("09_colecao_completa", _viewer())
	await _close_all()
	# Varal cheio: escolher qual sai.
	for id: String in ["h_arrival", "h_first_night", "h_growth_puppy"]:
		state.call("feature_photo", id)
	await _open_album()
	await _open_card("h_first_trick")
	await _touch("FeatureButton")
	await _shot("10_varal_cheio", _viewer())
	await _close_all()
	# Comparar antes/depois quando existe melhoria.
	await _open_album()
	await _open_card("h_first_night")
	if _node("CompareButton") != null:
		await _touch("CompareButton")
		await _shot("11_comparar", _viewer())
	await _close_all()
	# Carta fechada: revelação.
	state.call("dev_seal_photo", "f_bath")
	await _open_album()
	(load("res://scripts/ui/card_reveal.gd") as GDScript).call("open", "f_bath")
	await _pause(0.6)
	_hide_modals()
	await _shot("12_carta_fechada", _viewer())
	await _touch("OpenCard")
	await _pause(1.0)
	await _shot("13_resultado_abrir", _viewer())
	await _close_all()
	print("ALBUM V2 SHOTS: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(int(failures > 0))
