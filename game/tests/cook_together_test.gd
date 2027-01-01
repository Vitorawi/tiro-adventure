extends SceneTree
## Cozinhar junto v3 (docs/plans/cozinha/JUNTO_V3_JOGO.md): tela cheia, cartão de abertura, partida inteira por toque
## real (eventos de mouse empurrados pela viewport, decididos pelo robô), pausa sem gastar, Pular (1 estrela),
## "Tentar de novo" guarda a melhor, registro uma vez só (inclusive ao fechar no cartão final), Dar ao Tiro, Guardar,
## Gororoba pelo minigame, Vibrar e os botões da cozinha. O motor tem teste próprio (cook_play_test).
##   godot --headless --path game -s res://tests/cook_together_test.gd

var failures := 0
var state: Node
var events: Node
var db: Node
var main: Control
const Bot := preload("res://tests/helpers/cook_play_bot.gd")

var rules: Script
var cook: Script
var together: Script
var haptics: Script
var toasts: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("COOK TOGETHER: " + message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func count(item: String) -> int:
	return int(state.get("inventory").call("count", item))


func give(item: String, amount: int) -> void:
	state.get("inventory").call("add", item, amount)
	events.state_changed.emit()


func queue() -> Array:
	return state.call("station", "stove").queue


func game() -> Control:
	return together.call("current") as Control


func reset_world(day: int = 1) -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.set("coins", 5000)
	state.call("dev_week_goto", day)
	state.call("dev_week_hour", 19)  # o Inventar do dia 1 abre no jantar
	for id: String in state.get("stations"):
		state.get("stations")[id].queue.clear()
	state.get("inventory").call("from_dict", {})
	state.set("animals", {})
	toasts.clear()


# --- Toque real -------------------------------------------------------------------------------

## A "mão" do robô: converte o ponto do mundo em tela e empurra o toque pela viewport.
class Hand extends RefCounted:
	var test: SceneTree
	func press(point: Vector2) -> void:
		test.call("mouse", point, true)
	func move(point: Vector2) -> void:
		test.call("drag", point)
	func release(_point: Vector2 = Vector2.INF) -> void:
		test.call("mouse", test.get("_last_world"), false)


var _last := Vector2.ZERO
var _last_world := Vector2.ZERO


func at(point: Vector2) -> Vector2:
	return (game().call("to_screen", point) as Vector2) + game().global_position


func mouse(point: Vector2, pressed: bool) -> void:
	_last_world = point
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = pressed
	click.position = at(point)
	click.global_position = click.position
	click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	_last = click.position
	root.push_input(click)


func drag(point: Vector2) -> void:
	_last_world = point
	var motion := InputEventMouseMotion.new()
	motion.position = at(point)
	motion.global_position = motion.position
	motion.relative = motion.position - _last
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	_last = motion.position
	root.push_input(motion)


## Toque de verdade num botão da interface (centro do botão).
func click(button: Control) -> void:
	check(button != null and button.is_visible_in_tree(), "botão para tocar")
	if button == null:
		return
	var where := button.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = where
		event.global_position = where
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(event)
	await frames(2)


func part(node_name: String) -> Control:
	var current := game()
	if current == null:
		return null
	var found := current.find_children(node_name, "Control", true, false)
	for node: Node in found:
		if not node.is_queued_for_deletion() and (node as Control).is_visible_in_tree():
			return node as Control
	return null


## Espera o cartão assentar (entra com animação).
func settle() -> void:
	await create_timer(0.6).timeout


## Joga a partida inteira por toque real; `quality` 0 lento, 2 perfeito.
func play(quality: int, seed_value: int = 5) -> void:
	var current := game()
	current.set("manual", true)
	var brain: RefCounted = Bot.brain(quality, seed_value)
	var hand := Hand.new()
	hand.test = self
	brain.set("hand", hand)
	var steps := 0
	var run: RefCounted = current.get("run")
	while str(current.get("phase")) != "done" and steps < 60 * 200:
		brain.call("tick", run, 1.0 / 60.0)
		current.call("advance", 1.0 / 60.0)
		steps += 1
	check(str(current.get("phase")) == "done", "a partida termina (%s, etapa %s)" % [current.get("phase"), run.get("stage")])
	await frames(3)
	await settle()


func quiet_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


func open_game(items: Array, chosen: Dictionary, type: String, key: String = "") -> Control:
	quiet_modals()
	var spec := {"name": "Prato", "output": "", "items": items, "mastery_key": key,
		"check": func() -> String: return state.call("cook_invented_error", chosen, type),
		"cook": func(stars: int, together_flag: bool) -> String: return state.call("cook_invented", chosen, type, stars, together_flag)}
	together.call("open", main, spec)
	await frames(3)
	await settle()
	return game()


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	db = root.get_node("Database")
	rules = load("res://scripts/state/cook_rules.gd")
	cook = load("res://scripts/ui/cook_panel.gd")
	together = load("res://scripts/ui/cook_together.gd")
	haptics = load("res://scripts/ui/haptics.gd")
	Motion.reduced = true
	events.toast_requested.connect(func(text: String) -> void: toasts.append(text))
	check((db.call("cooking_problems") as Array).is_empty(), "cooking.json coerente: %s" % [db.call("cooking_problems")])
	check(is_equal_approx(float(rules.call("time_cut", 1)), 0.25) and is_equal_approx(float(rules.call("time_cut", 3)), 0.75) and is_equal_approx(float(rules.call("time_factor", 3)), 0.25), "estrelas cortam 25%, 50%, 75%")
	reset_world()
	root.size = Vector2i(360, 780)  # toque real no tamanho do celular
	await frames(2)
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(4)
	quiet_modals()
	await _open_pause_skip()
	await _perfect_give()
	await _first_is_given()
	await _retry_keeps_best()
	await _close_on_card()
	await _keep_and_gororoba()
	await _buttons()
	print("COOK TOGETHER: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _stock() -> Dictionary:
	reset_world()
	give("carrot", 2)
	give("potato", 2)
	return {"carrot": 1, "potato": 1}


func _untouched() -> bool:
	return count("carrot") == 2 and count("potato") == 2 and queue().is_empty()


# --- Abrir, pausar, sair e Pular ------------------------------------------------------------------

func _open_pause_skip() -> void:
	var chosen := _stock()
	var playing := await open_game(["carrot", "potato"], chosen, "papinha")
	check(playing != null and str(playing.get("phase")) == "intro", "o minigame abre no cartão de abertura (%s)" % (playing.get("phase") if playing else ""))
	check(not (main.get("_hud") as Control).visible, "tela cheia: o HUD some")
	check(not (main.get_node("Layout/Screens") as Control).visible, "a tela de trás fica escondida")
	for node_name: String in ["CookButton", "SkipButton"]:
		var button := part(node_name)
		check(button != null and button.size.y >= 48.0, "%s no cartão, com 48 de altura (%s)" % [node_name, button.size if button else null])
	await click(part("CookButton"))
	check(str(playing.get("phase")) == "picar", "Cozinhar! começa no Picar (%s)" % playing.get("phase"))
	for node_name: String in ["HelpButton", "QuitButton"]:
		var button := part(node_name)
		check(button != null and button.size.x >= 44.0 and button.size.y >= 44.0, "%s ≥ 44 (%s)" % [node_name, button.size if button else null])
	check(_untouched(), "abrir não gasta nada")
	await create_timer(1.3).timeout  # a etapa entra e o ingrediente chega
	await click(part("HelpButton"))
	check(bool(playing.get("run").get("demo")), "o ? repete a demonstração com o tempo parado")
	await click(part("QuitButton"))
	check(bool(playing.get("paused")) and part("ContinueButton") != null and part("QuitCardButton") != null, "o X pausa")
	await click(part("ContinueButton"))
	check(not bool(playing.get("paused")) and part("ContinueButton") == null, "Continuar volta ao jogo")
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key)
	await frames(2)
	await settle()
	check(bool(playing.get("paused")), "Esc pausa")
	await click(part("QuitCardButton"))
	check(game() == null and _untouched(), "Sair sem gastar não gasta nem entra na fila")
	check((main.get("_hud") as Control).visible and (main.get_node("Layout/Screens") as Control).visible, "ao sair o HUD e a tela voltam")
	playing = await open_game(["carrot", "potato"], chosen, "papinha")
	await click(part("SkipButton"))
	check(game() == null and queue().size() == 1 and str(queue()[0].recipe) == "puppy_mash", "Pular põe a papinha na fila")
	check(count("carrot") == 1 and count("potato") == 1, "Pular gasta os ingredientes (1 prato)")
	check(int(state.call("recipe_stars", "puppy_mash")) == 1, "Pular sai com 1 estrela")
	check(float(db.call("entry_seconds", queue()[0])) == float(db.get("recipes")["puppy_mash"].seconds), "Pular usa o tempo cheio")
	state.get("inventory").call("from_dict", {})
	toasts.clear()
	together.call("open", main, {"items": ["carrot"], "check": func() -> String: return state.call("cook_invented_error", {"carrot": 1, "potato": 1}, "papinha"), "cook": func(_s: int, _t: bool) -> String: return ""})
	check(game() == null and toasts.size() == 1, "sem ingrediente o minigame não abre e avisa (%s)" % [toasts])


# --- Partida perfeita e Dar ao Tiro ----------------------------------------------------------------

func _perfect_give() -> void:
	var chosen := _stock()
	var playing := await open_game(["carrot", "potato"], chosen, "papinha", "recipe:puppy_mash")
	await click(part("CookButton"))
	haptics.set("calls", [] as Array[int])
	await play(2)
	check(not (haptics.get("calls") as Array).is_empty(), "Vibrar: os acertos dão toque")
	check(int(playing.get("best_stars")) == 3, "partida perfeita: 3 estrelas (%s, %s)" % [playing.get("best_stars"), playing.get("run").get("counts")])
	check(_untouched(), "no cartão final nada foi gasto ainda")
	var stars := part("ResultStars")
	check(stars != null and int(stars.get_meta("count")) == 3, "o cartão mostra 3 estrelas")
	check(part("TimeChip") != null and _texts(part("TimeChip")).any(func(t: String) -> bool: return t.contains("75")), "chip do tempo cortado (−75%)")
	check(part("StageBars") != null and part("RetryButton") == null, "barras por etapa; com 3 estrelas não há Tentar de novo")
	check(part("GiveToTiro") != null and part("KeepDish") != null, "tem Dar ao Tiro e Guardar")
	for node_name: String in ["GiveToTiro", "KeepDish"]:
		var rect := part(node_name).get_global_rect()
		check(rect.size.y >= 48.0 and Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(rect), "%s inteiro na tela (%s)" % [node_name, rect])
	state.call("dev_week_goto", 3)
	state.call("dev_week_hour", 12)
	state.get("progress").tricks["sit"] = true
	state.get("progress").stats["trick:sit"] = 3
	var fed_before: int = int(state.get("progress").call("stat", "feed:puppy_mash"))
	await click(part("GiveToTiro"))
	var trick := main.find_child("MealTrick", true, false)
	if trick != null:
		trick.set("manual", true)
		trick.call("finish_load")
		trick.call("advance", 0.5)
		await frames(2)
	var skip := main.find_child("MealTrickSkip", true, false) as Button
	check(skip != null and count("puppy_mash") == 1, "prato pronto também abre o pedido e espera para servir")
	if skip != null:
		skip.pressed.emit()
		await frames(2)
	check(queue().is_empty() and count("puppy_mash") == 0, "Dar ao Tiro: o lote saiu da fila na hora e foi comido")
	check(int(state.get("progress").call("stat", "feed:puppy_mash")) == fed_before + 1, "o Tiro comeu a papinha")
	check(count("carrot") == 1 and int(state.call("recipe_stars", "puppy_mash")) == 3, "1 prato gasto, 3 estrelas na receita")
	check(game() == null and main.get("_current_screen") == &"pet", "o minigame fecha e abre a tela do Tiro")


func _texts(node: Node) -> Array[String]:
	var result: Array[String] = []
	for label in node.find_children("*", "Label", true, false):
		result.append((label as Label).text)
	return result


# --- A primeira, na aula ---------------------------------------------------------------------------

## Mesmo sem as 3 estrelas, a primeira papinha só segue pelo Dar ao Tiro: nem Guardar, nem de novo, nem voltar.
func _first_is_given() -> void:
	var chosen := _stock()
	var week: Object = state.get("week")
	(week.get("tutorial") as Dictionary)["arrival"] = {"done": true}
	(week.get("tutorial") as Dictionary).erase("cook")
	var playing := await open_game(["carrot", "potato"], chosen, "papinha", "recipe:puppy_mash")
	await play(0, 3)
	check(part("GiveToTiro") != null and part("KeepDish") == null and part("RetryButton") == null, "na aula só existe Dar ao Tiro")
	playing.call("_back")
	await frames(3)
	check(game() != null and part("GiveToTiro") != null, "voltar não tira da aula")
	if OS.get_cmdline_user_args().has("--shots"):
		await create_timer(1.2).timeout
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../build/screenshots/aula_dar.png"))
	await click(part("GiveToTiro"))
	await frames(4)
	check(count("puppy_mash") == 0 and queue().is_empty() and main.get("_current_screen") == &"pet", "e o toque dá a papinha ao Tiro")


# --- Tentar de novo guarda a melhor ----------------------------------------------------------------

func _retry_keeps_best() -> void:
	var chosen := _stock()
	(load("res://scripts/ui/week_tutorial.gd") as GDScript).call("finish", "cook")  # a aula já passou
	var playing := await open_game(["carrot", "potato"], chosen, "papinha", "recipe:puppy_mash")
	(playing.get("_rng") as RandomNumberGenerator).seed = 7  # mesma partida toda vez
	playing.set("manual", true)  # o relógio de verdade não entra na conta
	await click(part("CookButton"))
	await play(0, 3)
	var first := int(playing.get("best_stars"))
	check(first < 3 and part("RetryButton") != null and part("Tip") != null, "partida lenta: Tentar de novo e uma dica (%d estrelas)" % first)
	check(_untouched(), "tentar não gasta")
	await click(part("RetryButton"))
	check(str(playing.get("phase")) == "picar", "Tentar de novo recomeça do Picar (%s)" % playing.get("phase"))
	await play(2)
	check(int(playing.get("best_stars")) == 3, "a melhor tentativa conta")
	await click(part("KeepDish"))
	check(game() == null and queue().size() == 1 and count("carrot") == 1, "Guardar registra uma vez só")
	check(float(queue()[0].job.seconds) == float(db.get("recipes")["puppy_mash"].seconds) * 0.25, "o tempo cortado fica no lote")
	# Uma tentativa pior depois de uma melhor não rebaixa o que vai para a fila.
	chosen = _stock()
	playing = await open_game(["carrot", "potato"], chosen, "papinha", "recipe:puppy_mash")
	(playing.get("_rng") as RandomNumberGenerator).seed = 7  # mesma partida toda vez
	playing.set("manual", true)  # o relógio de verdade não entra na conta
	await click(part("CookButton"))
	await play(0, 3)
	playing.set("best_stars", 3)  # como se uma tentativa anterior tivesse sido perfeita
	await click(part("RetryButton"))
	await play(0, 3)
	check(int(playing.get("last_stars")) < 3 and int(playing.get("best_stars")) == 3, "a tentativa pior não rebaixa (%s/%s)" % [playing.get("last_stars"), playing.get("best_stars")])
	await click(part("KeepDish"))
	check(queue().size() == 1 and float(queue()[0].job.seconds) == float(db.get("recipes")["puppy_mash"].seconds) * 0.25, "vai para a fila com a melhor")


# --- Fechar no cartão final guarda ------------------------------------------------------------------

func _close_on_card() -> void:
	var chosen := _stock()
	var playing := await open_game(["carrot", "potato"], chosen, "papinha", "recipe:puppy_mash")
	await click(part("CookButton"))
	await play(2)
	playing.call("cancel")
	playing.call("cancel")
	await frames(3)
	check(game() == null and queue().size() == 1 and count("carrot") == 1 and count("potato") == 1, "fechar no cartão = Guardar, uma vez")
	chosen = _stock()
	playing = await open_game(["carrot", "potato"], chosen, "papinha", "recipe:puppy_mash")
	await click(part("CookButton"))
	await play(2)
	playing.queue_free()  # a tela fechada por fora (cena trocada) também não perde o prato
	await frames(3)
	check(queue().size() == 1 and count("carrot") == 1, "fechada por qualquer motivo: registra uma vez (%d)" % queue().size())


# --- Gororoba ----------------------------------------------------------------------------

func _keep_and_gororoba() -> void:
	# Três ingredientes que não combinam em nenhum tipo.
	reset_world()
	give("carrot", 2)
	give("apple", 2)
	give("potato", 2)
	var house := main.find_child("World_house", true, false) as Control
	main.call("_on_world_requested", "house", "")
	main.call("show_screen", &"map")
	await frames(4)
	quiet_modals()
	house = main.find_child("World_house", true, false) as Control
	house.call("close_tray")
	house.call("open_station_tray", "stove", "")
	await frames(4)
	var panel := cook.call("current") as Control
	check(panel != null, "painel do fogão aberto")
	if panel == null:
		return
	panel.call("_set_mode", true)
	for ingredient: String in ["cenoura", "maca", "batata"]:
		panel.call("put", ingredient)
		await create_timer(0.6).timeout
	(panel.find_child("InvCookButton", true, false) as Button).pressed.emit()
	await frames(2)
	# 04/12/2026: a Gororoba também passa pelo minigame (antes ia direto à fila e parecia sumir com tudo).
	check(game() != null, "Gororoba abre o minigame")
	check(queue().is_empty(), "nada sai antes do fim do minigame")
	if game() != null:
		game().call("skip")
		await frames(3)
	check(queue().size() == 1 and str(db.call("entry_output", queue()[0])) == "gororoba", "Gororoba entra na fila ao fim do minigame")
	panel.call("close", true)
	await frames(2)


# --- Botões da cozinha ---------------------------------------------------------------------------

func _buttons() -> void:
	reset_world()
	give("carrot", 2)
	give("potato", 2)
	main.call("_on_world_requested", "house", "")
	main.call("show_screen", &"map")
	await frames(4)
	quiet_modals()
	var house := main.find_child("World_house", true, false) as Control
	house.call("close_tray")
	house.call("open_station_tray", "stove", "")
	await frames(4)
	cook.set("invent_mode", false)
	var panel := cook.call("current") as Control
	check(panel != null, "painel do fogão aberto (Pratos)")
	if panel == null:
		return
	panel.call("_set_mode", false)
	await frames(2)
	panel.call("_select_dish", "puppy_mash")
	await frames(2)
	var together_button := panel.find_child("TogetherButton", true, false) as Control
	check(together_button != null, "Pratos tem o botão Cozinhar junto")
	(together_button as Button).pressed.emit()
	await frames(2)
	check(game() != null and str(game().get("phase")) == "intro", "Cozinhar junto da aba Pratos abre o minigame")
	game().call("cancel")
	await frames(2)
	check(count("carrot") == 2 and queue().is_empty(), "sair não gasta nada")
	# Inventar: o botão do cartão abre o minigame e, ao Pular, os espaços esvaziam.
	panel.call("_set_mode", true)
	for ingredient: String in ["cenoura", "batata"]:
		panel.call("put", ingredient)
		await create_timer(0.6).timeout
	(panel.find_child("InvCookButton", true, false) as Button).pressed.emit()
	await frames(2)
	check(game() != null, "Cozinhar junto da aba Inventar abre o minigame")
	game().call("skip")
	await frames(2)
	check(queue().size() == 1 and (panel.get("picks") as Array).is_empty(), "Pular no Inventar cozinha e esvazia os espaços")
	panel.call("close", true)
	await frames(2)
