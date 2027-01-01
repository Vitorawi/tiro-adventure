extends SceneTree
## Caderno do Tiro (`NotebookScreen`): tudo tem uma folha, menos prato; a novidade chega uma vez; o prêmio paga uma vez; e,
## com TOQUE REAL, abrir pelo botão, trocar de lugar, virar para uma coisa a lápis, ir até lá e a casca voltar ao normal.

var failures := 0
var state: Node
var db: Node
var main: Control
var model: Script


func _initialize() -> void:
	_run.call_deferred()
	create_timer(110.0).timeout.connect(func() -> void:
		push_error("CADERNO: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("CADERNO: " + message)
		print("  FAIL: ", message)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func screen() -> Control:
	return (load("res://scripts/ui/notebook/notebook_screen.gd") as Script).call("current") as Control


func part(id: String) -> Control:
	return screen().find_child(id, true, false) as Control if screen() != null else null


func text(id: String) -> String:
	var node := part(id) as Label
	return node.text if node != null else ""


func touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * point
	event.pressed = down
	Input.parse_input_event(event)


func tap_node(node: Control, what: String) -> void:
	check(node != null and node.is_visible_in_tree(), what + " está na tela")
	if node == null:
		return
	var point := node.get_global_transform() * (node.size / 2.0)
	touch(point, true)
	await wait(0.05)
	touch(point, false)
	await wait(0.15)


func tap(id: String) -> void:
	await tap_node(part(id), id)


func until(ready: Callable, seconds: float = 6.0) -> bool:
	var limit := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not ready.call():
		if Time.get_ticks_msec() > limit:
			return false
		await process_frame
	return true


func free_shell() -> bool:
	return ["_hud_blockers", "_tab_blockers", "_row2_blockers"].all(func(member: String) -> bool: return (main.get(member) as Dictionary).is_empty())


func _run() -> void:
	root.size = Vector2i(360, 780)
	Input.emulate_mouse_from_touch = true
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	model = load("res://scripts/ui/notebook/notebook_model.gd")
	state.call("reset")
	_everything_has_a_page()
	_news_once()
	_old_save()
	await _touching()
	print("CADERNO TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _everything_has_a_page() -> void:
	(root.get_node("Database").get("meals").secret as Dictionary)["active"] = true  # as páginas do pedido dourado continuam prontas; desligadas, quem confere é o secret_stew_test
	var all: Array = model.call("all")
	for id: String in db.get("items"):
		var left_out: bool = model.call("is_dish", id) or id in db.get("codex").leave_out
		check(left_out == (str(model.call("place_of", id)) == ""), "%s: %s" % [id, "prato não entra" if left_out else "precisa de um lugar"])
		if not left_out:
			check(id in all and model.call("picture", id) != null, id + ": tem desenho no caderno")
	check(all.size() == (all.reduce(func(seen: Dictionary, id: String) -> Dictionary: seen[id] = true; return seen, {}) as Dictionary).size(), "nada aparece em dois lugares")
	var clothes: Array = db.get("collections").keys().map(func(id: String) -> String: return "#" + id)
	for id: String in all + clothes:
		check(not (model.call("origins", id) as Array).is_empty(), id + ": o caderno diz como conseguir")
		var picture: Texture2D = model.call("picture", id)
		check(id.begins_with("#sponge") or maxf(picture.get_width(), picture.get_height()) >= 180.0, "%s: desenho miúdo estoura na folha (%s)" % [id, picture.get_size()])
	check((model.call("medals") as Array).size() == 23, "as medalhas das três linhas da semana")


func _news_once() -> void:
	check(not model.call("known", "carrot"), "começo: cenoura ainda a lápis")
	state.get("inventory").call("add", "carrot", 2)
	check(model.call("known", "carrot") and model.call("is_new", "carrot"), "ganhou cenoura: conhece e é novidade")
	state.get("inventory").call("remove", "carrot", 2)
	check(model.call("known", "carrot"), "gastou tudo: continua conhecendo")
	model.call("mark_shown", ["carrot"])
	check(not model.call("is_new", "carrot"), "vista uma vez, a novidade acaba")
	var copy: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
	state.call("reset")
	check(not model.call("known", "carrot"), "jogo novo começa a lápis")
	state.call("from_dict", copy)
	check(model.call("known", "carrot") and not model.call("is_new", "carrot"), "o jogo salvo lembra do que já foi visto")
	state.get("inventory").call("add", "wheat", 1)
	check(model.call("known", "wheat"), "depois de carregar, a Mochila continua avisando o caderno")


## Jogo salvo de antes do caderno: o que já tinha passado pela mão entra colorido, sem uma festa por coisa.
func _old_save() -> void:
	state.call("reset")
	state.get("progress").stats["harvest:potato"] = 3
	state.get("inventory").call("add", "wood", 4)
	var old: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
	old.erase("notebook")
	state.call("from_dict", old)
	check(model.call("known", "wood"), "jogo antigo: o que está na Mochila é conhecido")
	check(state.get("notebook").quiet, "jogo antigo: a primeira abertura é sem festa")
	check(not (load("res://scripts/ui/pet_notebook.gd") as Script).call("has_new"), "jogo antigo: o botão não acende por coisa velha")


func _touching() -> void:
	state.call("reset")
	state.call("dev_start_praca")
	state.call("_mark_all_seen")
	state.get("notebook").opened = 3
	state.get("notebook").quiet = false
	for lesson: Dictionary in db.get("week_tutorials"):
		state.get("week").tutorial[str(lesson.id)] = {"done": true}
	state.get("progress").seen["intro"] = true
	model.call("mark_shown", model.call("all"))
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await wait(1.0)
	(main.get("_modal_queue") as Array).clear()
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		(main.get(member) as CanvasLayer).hide()
	main.call("show_screen", &"pet")
	await wait(0.4)
	var before: Dictionary = state.call("to_dict").duplicate(true)
	await tap_node(main.find_child("ManualButton", true, false) as Control, "o botão Caderninho")
	check(await until(func() -> bool: return screen() != null and part("PlaceName") != null), "o botão abre o caderno num lugar")
	check(bool(main.call("hud_hidden")), "o caderno ocupa a tela inteira")
	await wait(2.5)
	for size: Vector2i in [Vector2i(428, 879), Vector2i(412, 915), Vector2i(360, 780)]:
		root.size = size
		await wait(0.4)
		var canvas := (screen().get("_canvas") as Control).get_global_rect()
		check(canvas.is_equal_approx(screen().get_global_rect()), "em %s o caderno cobre a tela, sem faixa do lado (%s)" % [size, canvas])
	await tap("Disc_criacoes")
	check(await until(func() -> bool: return text("PlaceName") == "Criações"), "tocar na bolinha troca de lugar (%s)" % text("PlaceName"))
	await wait(1.0)
	await tap("Disc_horta")
	await wait(1.2)
	var pencil := ""
	for id: String in model.call("place", "horta").items:
		if not model.call("known", id) and part("Card_" + id) != null:
			pencil = id
			break
	check(pencil != "", "a horta ainda tem coisa a lápis")
	await tap("Card_" + pencil)
	await wait(1.5)
	check(str((screen().get("view") as Dictionary).get("id", "")) == pencil if screen().get("view") is Dictionary else part("OriginTap") != null, "o cartão abre a folha da coisa")
	check(part("NotebookGo") != null or part("NotebookClosed") != null, "coisa a lápis diz aonde ir")
	screen().call("_open_place", "amigos")  # a fileira fica lá no fim
	await wait(1.4)
	await tap("Tab_tiro")
	await wait(1.4)
	for id: String in ["truques", "roupas", "medalhas", "diario"]:
		var disc := part("Disc_" + id)
		check(disc != null and Rect2(0, 0, 360, 780).encloses(disc.get_global_rect().grow(-8.0)), "grupo do Tiro à vista: " + id)
	await tap("Disc_medalhas")
	await wait(1.2)
	check(str(screen().get("group")) == "medalhas", "tocar no grupo abre as medalhas")
	for id: String in ["ajuda", "tiro", "mundo"]:
		await tap("Tab_" + id)
		await wait(1.2)
		check(str(screen().get("tab")) == id, "a barra leva a " + id)
	var after: Dictionary = state.call("to_dict")
	check(after.inventory == before.inventory and after.coins == before.coins, "folhear não muda a Mochila nem as moedas")
	await tap("Tab_sair")
	check(await until(func() -> bool: return screen() == null and main.find_child("NotebookScreen", true, false) == null), "Sair fecha o caderno")
	check(free_shell() and not bool(main.call("hud_hidden")), "a casca volta ao normal")
	await _treasure()
	await _go_there()


## Coleção completa: o prêmio se pega ali e paga uma vez.
func _treasure() -> void:
	var set_id: String = db.get("finds").sets.keys()[0]
	for id: String in db.get("finds").sets[set_id].items:
		state.get("inventory").call("add", id, 1)
		state.get("progress").stats["find_item:" + id] = 1
	state.emit_signal("state_changed") if state.has_signal("state_changed") else root.get_node("Events").emit_signal("state_changed")
	check((load("res://scripts/ui/pet_notebook.gd") as Script).call("has_new"), "prêmio esperando acende o botão")
	var coins := int(state.get("coins"))
	(load("res://scripts/ui/pet_notebook.gd") as Script).call("open", "collection:finds")
	check(await until(func() -> bool: return part("ClaimFind_" + set_id) != null, 12.0), "os tesouros mostram o prêmio")
	await wait(6.0)
	await tap("ClaimFind_" + set_id)
	await wait(1.0)
	var paid := int(state.get("coins")) - coins
	check(paid == int(db.get("finds").sets[set_id].rewards.get("coins", 0)) and set_id in state.get("finds").claimed_sets, "o prêmio paga o que promete (%d)" % paid)
	await wait(2.0)
	check(part("ClaimFind_" + set_id) == null or not part("ClaimFind_" + set_id).is_visible_in_tree(), "prêmio pego sai da folha")


## O Ir fecha o caderno e leva ao lugar no mapa.
func _go_there() -> void:
	screen().call("go", "item:carrot")
	await wait(2.0)
	await tap("NotebookGo")
	check(await until(func() -> bool: return screen() == null), "Ir fecha o caderno")
	check(await until(func() -> bool: return main.get("_current_screen") == &"map"), "Ir da cenoura leva ao mapa")
	check(await until(free_shell), "a casca volta ao normal depois do Ir")
