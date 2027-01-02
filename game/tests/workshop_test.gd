extends SceneTree
## A oficina nova (`WorkshopPanel`): bancada e as outras estações de fazer coisas, pelo jogo de verdade.
## Rodar: tools/test.ps1 -Level etapa -Exact -Tests workshop_test. Com janela, `-- --shots [--out=pasta]` grava as telas
## (use --fixed-fps 60: fora das fotos nada é desenhado).

var state: Node
var main: Control
var farm: Control
var cook: Script
var failures := 0
var shots := false
var folder := "res://../build/screenshots/workshop/"


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		shots = shots or arg == "--shots"
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	if not shots:
		root.size = Vector2i(360, 780)
	else:
		RenderingServer.render_loop_enabled = false  # precisa de --fixed-fps; tire se o jogo ganhar partículas de GPU
	_run.call_deferred()
	create_timer(150).timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		quit(1))


func check(ok: bool, message: String) -> void:
	print("ok: " if ok else "FALHOU: ", message)
	failures += int(not ok)


func panel() -> Control:
	return cook.call("current") as Control


func find(node_name: String) -> Control:
	return panel().find_child(node_name, true, false) as Control if panel() != null else null


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## Toque de verdade no meio do nó.
func tap(node: Control, at: Vector2 = Vector2(-1, -1)) -> void:
	var xf := node.get_global_transform_with_canvas()
	await tap_point(xf * (node.size / 2.0 if at.x < 0.0 else at))


func tap_point(point: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		event.position = point
		event.global_position = point
		root.push_input(event, true)
		await process_frame


func drag(from: Vector2, to: Vector2, steps: int = 12) -> void:
	for i in steps:
		var point := from.lerp(to, i / float(steps - 1))
		var event: InputEvent
		if i == 0 or i == steps - 1:
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = i == 0
			event.button_mask = MOUSE_BUTTON_MASK_LEFT if i == 0 else 0
		else:
			event = InputEventMouseMotion.new()
			event.button_mask = MOUSE_BUTTON_MASK_LEFT
		event.position = point
		event.global_position = point
		root.push_input(event, true)
		await process_frame


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])


func shot(shot_name: String, delay: float = 0.6) -> void:
	await wait(delay)
	_measure(shot_name)
	if not shots:
		return
	for hidden_name: String in ["TopNotice", "MomentNotice"]:
		var extra := main.find_child(hidden_name, true, false) as CanvasItem
		if extra: extra.hide()
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "%s_%dx%d.png" % [shot_name, image.get_width(), image.get_height()])
	RenderingServer.render_loop_enabled = false


## Dentro da tela, alvos de 44 px, texto de 12 px para cima e nada em cima de nada.
func _measure(label: String) -> void:
	var now := panel()
	if now == null:
		check(false, "[%s] oficina aberta" % label)
		return
	var screen := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	var bad: Array[String] = []
	for node: Node in now.find_children("*", "Button", true, false):
		var button := node as Button
		if not button.is_visible_in_tree() or button.size.x < 2.0:
			continue
		var xf := button.get_global_transform_with_canvas()
		var rect := Rect2(xf.origin, button.size * xf.get_scale())
		if button.get_parent().name == "Track":
			continue  # cartões das outras páginas
		if not screen.grow(4.0).encloses(rect):
			bad.append("fora: %s" % button.name)
		if minf(rect.size.x, rect.size.y) < 43.5 and not str(button.name).begins_with("PageDot"):
			bad.append("pequeno: %s %.0fx%.0f" % [button.name, rect.size.x, rect.size.y])
	for node: Node in now.find_children("*", "Label", true, false):
		var text := node as Label
		if text.text != "" and text.is_visible_in_tree() and text.get_theme_font_size("font_size") * text.get_global_transform_with_canvas().get_scale().x < 11.9:
			bad.append("letra: " + text.text)
	var recipe := find("Recipe")
	if recipe != null:
		if recipe.position.y < (96.0 if not (panel().get("orders") as Array).is_empty() else 10.0):
			bad.append("ficha em cima do varal (%.0f, tela %s, mesa %.0f, alto %.0f)" % [recipe.position.y, panel().get("_v"), panel().get("_mesa"), recipe.size.y])
		var button := recipe.find_child("QueueButton", true, false) as Control
		if button != null and button.visible and not Rect2(Vector2.ZERO, recipe.size).encloses(Rect2(button.position, button.size)):
			bad.append("botão fora da ficha")
		for unit: Control in recipe.get_node("Ingredients").get_children():
			if unit.position.x < -0.5 or unit.position.x + unit.size.x > (unit.get_parent() as Control).size.x + 0.5:
				bad.append("quadradinho fora da ficha: %s" % unit.name)
	check(bad.is_empty(), "[%s] medidas %s" % [label, bad])


func _add(items: Dictionary) -> void:
	for item: String in items:
		state.get("inventory").call("add", item, int(items[item]))


func _fresh(day: int = 11) -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("dev_week_goto", day)
	state.call("_mark_all_seen")
	state.set("coins", 5000)
	for id: String in state.get("stations"):
		state.get("stations")[id].queue.clear()
	state.get("inventory").call("from_dict", {})


func _open(focus: String = "", station: String = "workbench", world: String = "farm") -> void:
	for attempt in 5:
		cook.call("close_current", true)
		_hide_modals()
		main.call("_on_world_requested", world, "")
		main.call("show_screen", &"map")
		await wait(1.6)
		_hide_modals()
		farm = main.find_child("World_" + world, true, false) as Control
		farm.call("open_station_tray", station, focus)
		await wait(0.9)
		_hide_modals()
		if panel() != null:
			return


func _button_text() -> String:
	var button := find("QueueButton")
	return str(button.get_meta("caption", "")) if button != null and button.visible else ""


func _count(item: String) -> int:
	return int(state.get("inventory").call("count", item))


func _run() -> void:
	cook = load("res://scripts/ui/cook_panel.gd")
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", str(load("res://scripts/util/build_info.gd").call("data_dir")) + "workshop_descartavel.json")
	state = root.get_node("GameState")
	_fresh()
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(1.2)
	_hide_modals()
	await _chain()
	await _stations()
	await _full_table()
	await _locked()
	await _to_skills()
	print(str(get_script().resource_path).get_file().get_basename() + ": %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(int(failures > 0))


## Caixote com uma tábua só: o botão entra na tábua, faz as que faltam e volta sozinho.
func _chain() -> void:
	_fresh()
	_add({"wood": 9, "plank": 1})
	await _open("crate")
	check(panel() != null and panel().get_script().resource_path.ends_with("workshop_panel.gd"), "a bancada abre a oficina nova")
	check(str(panel().get("selected")) == "crate", "o Ir da receita já escolhe o projeto")
	await shot("a_caixote", 0.5)
	var plank := find("Ingredient_plank")
	check(plank != null and int(plank.get_meta("have")) == 1 and not bool(plank.get_meta("ok")), "a ficha mostra 1 de 3 tábuas")
	check(_button_text() == "Fazer tábua", "falta uma peça da própria mesa: o botão entra nela (%s)" % _button_text())
	await tap(find("QueueButton"))
	await wait(0.5)
	check(str(panel().get("selected")) == "plank" and find("BackProject").visible, "entrou na tábua e lembra do caixote")
	check(_button_text() == "Fazer 2", "faz só as duas que faltam (%s)" % _button_text())
	await shot("b_tabua", 0.3)
	await tap(find("QueueButton"))
	await shot("c_voando", 0.25)
	check(state.call("station", "workbench").queue.size() == 2 and _count("wood") == 3, "duas tábuas na mesa, seis madeiras gastas")
	await wait(1.4)
	check(str(panel().get("selected")) == "crate", "volta sozinho para o caixote")
	check(_button_text() == "Fazendo tábua", "enquanto espera, diz o que está sendo feito (%s)" % _button_text())
	await shot("d_fazendo", 0.4)
	for entry: Dictionary in state.call("station", "workbench").queue:
		entry.ready_at = float(entry.ready_at) - 10000.0
	root.get_node("Events").state_changed.emit()
	await wait(0.6)
	check(str(find("Slot_0").get_meta("state")) == "ready", "a tábua ficou pronta na mesa")
	check(_button_text() == "Pegar", "o botão pega o que está pronto (%s)" % _button_text())
	await shot("e_pronta", 0.3)
	await tap(find("Slot_0"))
	await wait(0.9)
	check(_count("plank") == 3 and state.call("station", "workbench").queue.is_empty(), "as duas entram juntas")
	check(_button_text() == "Fazer", "com tudo na mão, o caixote sai (%s)" % _button_text())
	await shot("f_da_para_fazer", 0.4)
	await tap(find("QueueButton"))
	await wait(0.9)
	check(state.call("station", "workbench").queue.size() == 1 and _count("plank") == 0, "o caixote foi para a mesa")
	_add({"wood": 12})
	await tap(await _card("plank"))
	await wait(0.4)
	check(find("MakeAllButton") == null or not find("MakeAllButton").visible, "com um lugar só não há ×N")
	find("CloseButton").pressed.emit()
	await wait(0.4)
	check(panel() == null, "Sair fecha")
	check((main.find_child("Screens", true, false) as Control).visible, "a tela de trás volta")


## Cartão de um projeto, na página dele.
func _card(id: String) -> Control:
	var pager: Control = panel().get("_pager")
	pager.call("show_id", id)
	await wait(0.4)
	return pager.call("card", id) as Control


## O que falta e não se faz aqui leva aonde nasce; a régua passa para as outras mesas do Sítio.
func _stations() -> void:
	_fresh()
	await _open("plank")
	check(_button_text() == "Buscar madeira", "sem madeira, manda buscar (%s)" % _button_text())
	_add({"wheat": 3, "milk": 4, "stone": 3})
	await wait(0.4)
	await shot("g_buscar", 0.2)
	check(find("Station_mill") != null and find("Station_dairy") != null, "a régua mostra as mesas do Sítio")
	await tap(find("Station_mill"))
	await wait(0.6)
	check(str(panel().get("station_id")) == "mill" and str(panel().get("selected")) == "flour", "trocou para o moinho sem fechar")
	await shot("h_moinho", 0.3)
	await tap(find("QueueButton"))
	await wait(0.6)
	check(state.call("station", "mill").queue.size() == 1, "a farinha foi para o moinho")
	await tap(find("Station_dairy"))
	await shot("i_queijaria", 0.7)
	for data: Array in [["atelier", "village", {"fiber": 9}], ["sewing", "park", {"wildflower": 3, "ribbon": 1, "yarn": 2}], ["blender", "house", {"strawberry": 5, "carrot": 1}]]:
		_add(data[2])
		await _open("", data[0], data[1])
		check(panel() != null and str(panel().get("station_id")) == data[0], "%s abre a mesma tela" % data[0])
		await shot("j_" + str(data[0]), 0.3)


func _full_table() -> void:
	_fresh()
	_add({"wood": 20, "stone": 12})
	await _open("plank")
	check(find("MakeAllButton").visible, "com material e lugar, aparece o ×2")
	await tap(find("MakeAllButton"))
	await wait(1.0)
	check(state.call("station", "workbench").queue.size() == 2, "×2 enche a mesa")
	check(_button_text() == "Mesa cheia", "a mesa cheia avisa (%s)" % _button_text())
	await shot("k_mesa_cheia", 0.4)
	var before := _count("wood")
	await tap(find("QueueButton"))
	await wait(0.3)
	check(_count("wood") == before, "tocar com a mesa cheia não gasta nada")


## Mesa do capítulo 15 de verdade: projetos trancados com o cadeado e o pedido no varal.
func _locked() -> void:
	state.call("reset")
	state.call("dev_start_praca")
	for chapter in [12, 13, 14]:
		for id: String in state.get("progress").call("main_quests", chapter):
			state.call("_dev_complete_quest", id)
	state.call("_mark_all_seen")
	state.set("coins", 900)
	state.call("dev_grant_upgrade", "workbench")
	_add({"wood": 4})
	await _open()
	await shot("l_historia", 0.4)
	var dressed: Array = (panel().get("_pager").get("_cards") as Dictionary).values()
	check(not dressed.is_empty(), "a caixa mostra os projetos")
	print("varal: ", (panel().get("orders") as Array).map(func(order: Dictionary) -> String: return order.id))


## O "Ver" do aviso de habilidade nova, com a oficina aberta, leva à cozinha.
func _to_skills() -> void:
	_fresh()
	await _open("plank")
	panel().call("go_skills", true)
	for i in 40:
		await wait(0.2)
		if panel() != null and bool(panel().get("skills_mode")):
			break
	check(panel() != null and str(panel().get("station_id")) == "stove" and bool(panel().get("skills_mode")), "o Ver das habilidades sai da oficina e abre a cozinha nelas")
