extends SceneTree
## Capturas e MEDIDAS da loja de animais "madeira ilustrada" (galinheiro e curral). NÃO é teste da suíte, mas imprime FAIL e
## sai com código 1 se a geometria sair torta. Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/animal_shop_shots.gd -- --out=animal_shop_wood
## PNGs em build/screenshots/<out>/animals_<largura>x<altura>_<tela>.png. Não grava o save pessoal.

const CREME_L := 37.6   # madeira da esquerda até o papel, em px de exibição de uma moldura de 372
const CREME_R := 34.4
const PLAQUE_CENTER := (83.9 + 294.2) / 2.0

var state: Node
var main: Control
var sheet: Control
var folder := "res://../build/screenshots/animal_shop_wood/"
var failures := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(600).timeout.connect(func() -> void: quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", message)


func _hide_modals() -> void:
	if state != null:
		state.call("finish_fishing_tutorial")
	var guide := main.find_child("WeekTutorial", true, false) if main != null else null
	if guide != null and guide.get_parent() is CanvasLayer:
		(guide.get_parent() as CanvasLayer).hide()
	for tutorial_name: String in ["AnglerTutorial", "AlbumTutorial"]:
		var extra_tutorial := main.find_child(tutorial_name, true, false) if main != null else null
		if extra_tutorial is CanvasItem:
			(extra_tutorial as CanvasItem).hide()
			extra_tutorial.queue_free()
	# As lições da primeira semana ficam como feitas: o véu e a mãozinha não entram na captura.
	var week: Variant = state.get("week") if state != null else null
	if week != null:
		for row: Dictionary in root.get_node("Database").get("week_tutorials"):
			week.tutorial[str(row.id)] = {"done": true}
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


func _unlock() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.get("animals").clear()
	state.set("coins", 5000)
	await create_timer(1.2).timeout
	_hide_modals()


func _near(a: float, b: float, tolerance: float) -> bool:
	return absf(a - b) <= tolerance


func _text_fits(label: Label, name_: String, tag: String) -> void:
	if label == null:
		return
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	var rect := label.get_global_rect()
	if not label.clip_text and label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		_check(width <= rect.size.x + 0.5, "[%s] %s passa da sua caixa (%.1f > %.1f): %s" % [tag, name_, width, rect.size.x, label.text])
	elif label.autowrap_mode != TextServer.AUTOWRAP_OFF:
		_check(label.get_line_count() <= 2 and label.get_visible_line_count() >= label.get_line_count(), "[%s] %s cortado (%d linhas): %s" % [tag, name_, label.get_line_count(), label.text])


func _transforms() -> Dictionary:
	var result := {}
	for node in root.find_child("AnimalShopBoard", true, false).find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree():
			result[str(control.get_path())] = [control.scale, control.size, control.get_global_rect().position]
	return result


func _open(shot_name: String, station: String = "chicken_coop") -> void:
	root.get_node("Events").sheet_requested.emit("Comprar animais", (load("res://scripts/ui/animal_shop_ui.gd") as Script).call("build", station))
	await create_timer(1.0).timeout
	_hide_modals()
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "animals_%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])
	var before := _transforms()
	for i in 60:
		await process_frame
	var after := _transforms()
	for key: String in before:
		if after.has(key):
			_check(before[key][0] == after[key][0], "[%s] escala mudou em %s" % [shot_name, key])
			_check((before[key][1] as Vector2).is_equal_approx(after[key][1]), "[%s] tamanho mudou em %s" % [shot_name, key])
	_measure(shot_name)


func _measure(tag: String) -> void:
	for fail: String in (load("res://tests/helpers/shop_v2_measure.gd") as Script).call("measure", root, tag, "AnimalShopBoard"):
		failures += 1
		print("  FAIL: ", fail)
	var body := root.find_child("AnimalShopBoard", true, false)
	if body == null:
		return
	var seen := 0
	for figure in body.find_children("Figure", "TextureRect", true, false):
		var disc := figure.get_parent() as Control
		if disc.is_visible_in_tree() and root.get_visible_rect().encloses(disc.get_global_rect()):
			_check_figure(figure as Control, disc, tag, str(disc.get_parent().name))
			seen += 1
	_check(seen > 0, "[%s] nenhum animal na grade" % tag)


func _close() -> void:
	root.get_node("Events").sheet_close_requested.emit()
	await create_timer(0.6).timeout


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "animals_descartavel.json"))
	state = root.get_node("GameState")
	Motion.reduced = false
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	sheet = main.find_child("Sheet", true, false)
	_hide_modals()

	# a: galinheiro com moedas e espaço, ruiva/preta bloqueadas pelos ovos
	await _unlock()
	state.get("progress").stats["produce:egg"] = 3
	state.call("_changed")
	await _open("a_galinheiro")
	await _close()

	# b: curral
	await _unlock()
	state.get("progress").stats["produce:milk"] = 0
	state.call("_changed")
	await _open("b_curral", "cow_barn")
	await _close()

	# c: tudo liberado (ruiva e preta já valem)
	await _unlock()
	await _open("c_liberado")
	await _close()

	# d: sem moedas
	await _unlock()
	state.set("coins", 10)
	await _open("d_sem_moedas")
	await _close()

	# e: abrigo cheio
	await _unlock()
	state.get("animals")["chicken_white"] = 4
	state.call("_changed")
	await _open("e_cheio")
	await _close()

	# f: já tem vários (selo ×N) e sobra uma vaga
	await _unlock()
	state.get("animals")["chicken_white"] = 2
	state.call("_changed")
	await _open("f_tem_varios")
	await _close()

	# g: curral com vários e nome longo
	await _unlock()
	state.get("animals")["cow_white"] = 1
	state.get("animals")["cow_brown"] = 1
	var cfg: Dictionary = root.get_node("Database").get("animals")
	var old_name: String = cfg["chicken_white"]["name"]
	cfg["chicken_white"]["name"] = "Galinha branquinha da vovó"
	state.call("_changed")
	await _open("g_nome_longo")
	cfg["chicken_white"]["name"] = old_name
	await _close()

	# h: muitos animais (10): a grade rola, com a barra fina à direita
	await _unlock()
	var extra: Array[String] = []
	for i in 9:
		var copy: Dictionary = (cfg["chicken_white"] as Dictionary).duplicate(true)
		copy["name"] = "Galinha extra %d" % i
		cfg["extra_%d" % i] = copy
		extra.append("extra_%d" % i)
	state.call("_changed")
	await _open("h_muitos")
	for key in extra:
		cfg.erase(key)
	await _close()

	# i: galinheiro cheio com a ampliação ainda por comprar: linha "Ampliar"
	await _unlock()
	state.get("progress").owned.erase("chicken_coop_2")
	state.get("animals")["chicken_white"] = 2
	state.call("_changed")
	await _open("i_ampliar")
	await _close()

	print("ANIMAL SHOP SHOTS: ", "OK" if failures == 0 else "%d FAIL" % failures)
	quit(0 if failures == 0 else 1)


## Pixels visíveis do sprite dentro do círculo do disco (folga >= 2 px) e retângulo visível centrado.
func _check_figure(figure: Control, disc: Control, tag: String, card_name: String) -> void:
	var texture := (figure as TextureRect).texture
	var image := texture.get_image()
	var used := image.get_used_rect()
	var f := figure.size.x / float(texture.get_width())
	var dr := disc.get_global_rect()
	var origin := figure.get_global_rect().position
	var visible := Rect2(origin + Vector2(used.position) * f, Vector2(used.size) * f)
	_check(_near(visible.get_center().x, dr.get_center().x, 1.0) and _near(visible.get_center().y, dr.get_center().y, 1.0), "[%s] animal visível fora do centro do disco em %s (%s x %s)" % [tag, card_name, visible.get_center(), dr.get_center()])
	var radius := dr.size.x / 2.0 - 2.0
	var worst := 0.0
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			if image.get_pixel(x, y).a < 0.1:
				continue
			var near_corner := origin + Vector2(x, y) * f
			for corner in [Vector2.ZERO, Vector2(f, 0), Vector2(0, f), Vector2(f, f)]:
				worst = maxf(worst, (near_corner + corner - dr.get_center()).length())
	_check(worst <= radius + 0.01, "[%s] animal vaza do disco em %s (%.1f > raio %.1f, fator %.2f)" % [tag, card_name, worst, radius, f])
