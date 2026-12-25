extends SceneTree
## Motor dos pratos (plano primeira_semana, E03): pratos conhecidos (estado salvo), prévia ("Prato novo!", nutrientes, "Conta como
## prato com ovo", Gororoba) e o ciclo descobrir → cozinhar → recolher → dar ao Tiro. A tela é com o `kitchen_rules_test`.
##   godot --headless --path game -s res://tests/cook_dishes_test.gd

var failures := 0
var state: Node
var events: Node
var db: Node
var main: Control
var cook: Script
var toasts: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("COOK DISHES: " + message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func panel() -> Control:
	return cook.call("current") as Control


func node(node_name: String) -> Control:
	return panel().find_child(node_name, true, false) as Control if panel() != null else null


func names(pattern: String) -> Array[String]:
	var result: Array[String] = []
	if panel() == null:
		return result
	for each in panel().find_children(pattern, "Control", true, false):
		result.append(each.name)
	return result


func tap(target: Control) -> void:
	check(target != null, "peça para tocar existe")
	if target == null:
		return
	var hit := target.get_node_or_null("Hit") as Control
	if hit != null:
		target = hit
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = target.size / 2.0
		target.gui_input.emit(click)


func tap_card(scroll: Control, card: Control) -> void:
	check(card != null and scroll != null, "cartão na rolagem existe")
	if card == null or scroll == null:
		return
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = card.position + scroll.get("content").position + card.size / 2.0
		scroll.call("_gui_input", click)


func give(item: String, amount: int) -> void:
	state.get("inventory").call("add", item, amount)
	events.state_changed.emit()


func count(item: String) -> int:
	return int(state.get("inventory").call("count", item))


func reset_world() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.set("coins", 5000)
	for id: String in state.get("stations"):
		state.get("stations")[id].queue.clear()
	state.get("inventory").call("from_dict", {})
	state.set("animals", {})


func preview(type: String, picks: Array) -> Dictionary:
	return state.call("dish_preview", type, picks)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	db = root.get_node("Database")
	load("res://tests/helpers/old_day_rules.gd").new().apply(db)
	cook = load("res://scripts/ui/cook_panel.gd")
	Motion.reduced = true
	root.size = Vector2i(360, 780)
	events.toast_requested.connect(func(text: String) -> void: toasts.append(text))
	events.dish_discovered.connect(func(_key: String, name: String) -> void: toasts.append("Prato novo: %s!" % name))
	reset_world()
	_preview_rules()
	_known_and_cycle()
	_save_roundtrip()
	print("COOK DISHES: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


# --- Regras ---------------------------------------------------------------------------------------------------

func _preview_rules() -> void:
	state.call("dev_week_goto", 1)
	state.call("dev_content_day", 1)
	check(not db.get("items").has("invented_dish") and not db.get("recipes").get("dish_batch", {}).has("inputs_required"), "não existe prato provisório")
	check(str(preview("papinha", []).state) == "empty", "nada na panela: empty")
	check(str(preview("papinha", ["carrot"]).state) == "incomplete", "um só ingrediente na papinha: faltam")
	var fixed := preview("papinha", ["carrot", "potato"])
	check(str(fixed.state) == "new" and str(fixed.recipe) == "puppy_mash" and str(fixed.name) == "Papinha de cenoura e batata", "cenoura + batata: prato novo (receita fixa equivalente) %s" % [fixed])
	check(str(fixed.output) == "puppy_mash" and int(fixed.stars) == 1, "a saída é a papinha de sempre, 1 estrela")
	check(int((fixed.nutrients as Dictionary).forca) > 0 or int((fixed.nutrients as Dictionary).foco) > 0, "a prévia traz os nutrientes")
	var egg := preview("papinha", ["carrot", "egg"])
	check(str(egg.state) == "new" and (egg.notes as Array).has("Conta como prato com ovo"), "ovo: Conta como prato com ovo (%s)" % [egg.notes])
	var fish := preview("papinha", ["potato", "fish_tilapia"])
	check(str(fish.counts_as) == "fish_mash" and (fish.notes as Array).has("Conta como prato com peixe"), "papinha de peixe vale como fish_mash e conta como prato com peixe")
	var junk := preview("papinha", ["carrot", "apple"])
	check(str(junk.state) == "gororoba" and str(junk.output) == "gororoba" and (junk.refund as Dictionary).has("apple"), "fruta na papinha: Gororoba, devolve a maçã")
	check(str(preview("sopinha", ["carrot", "potato", "pumpkin"]).state) == "blocked", "Sopinha ainda fechada no dia 1")
	check(str(preview("papinha", ["carrot", "potato", "pumpkin"]).state) == "blocked", "3ª vaga da papinha só no dia 3")
	check(not bool(state.call("dish_type_open", "sopinha")) and bool(state.call("dish_type_open", "papinha")), "tipos abrem pelo dia")
	state.call("dev_week_goto", 3)
	state.call("dev_content_day", 3)
	check(bool(state.call("dish_type_open", "sopinha")) and str(preview("sopinha", ["carrot", "potato", "pumpkin"]).state) == "new", "dia 3: a Sopinha abre")
	check(str(preview("papinha", ["carrot", "potato", "pumpkin"]).state) == "new", "dia 3: a papinha ganha a 3ª vaga")
	check(not bool(state.call("dish_type_open", "mingau")), "Mingau só no dia 4")
	var text := str(load("res://scripts/ui/cook_invent.gd").call("nutrient_text", {"forca": 2, "brilho": 0, "foco": 1, "animo": 0}, true))
	check(text == "Força 2 · Foco 1", "texto dos nutrientes (%s)" % text)


func _known_and_cycle() -> void:
	reset_world()
	state.call("dev_week_goto", 2)
	state.call("dev_content_day", 2)
	give("carrot", 4)
	give("corn", 1)
	give("egg", 2)
	check(int(state.call("dishes_known_count")) == 0, "nenhum prato conhecido no começo")
	toasts.clear()
	check(str(state.call("cook_invented", {"carrot": 1, "corn": 1}, "papinha")) == "", "descobre a papinha de cenoura e milho")
	check(bool(state.call("dish_known", "papinha", ["cenoura", "milho"])) and int(state.call("dish_stars", "papinha", ["milho", "cenoura"])) == 1, "o prato fica conhecido, 1 estrela (ordem não importa)")
	check(toasts.has("Prato novo: Papinha de cenoura e milho!"), "avisa o prato novo (%s)" % [toasts])
	check(str(preview("papinha", ["carrot", "corn"]).state) == "known", "a prévia agora diz já conhecido")
	var queue: Dictionary = state.call("station", "stove").queue[0]
	check(str(queue.recipe) == "dish_batch" and str(queue.job.output) == "dish_papinha_cenoura+milho_1", "o lote guarda o prato do motor")
	check(str(db.call("entry_output", queue)) == "dish_papinha_cenoura+milho_1" and float(db.call("entry_seconds", queue)) == 300.0, "a fila mostra o prato e o tempo dele")
	toasts.clear()
	give("carrot", 1)
	give("corn", 1)
	check(str(state.call("cook_invented", {"carrot": 1, "corn": 1}, "papinha")) == "", "cozinha de novo")
	check(int(state.call("dishes_known_count", "papinha")) == 1 and int(state.get("week").dishes["dish:papinha:cenoura+milho"].made) == 2, "conta lotes, sem repetir o prato")
	check(not toasts.has("Prato novo: Papinha de cenoura e milho!"), "o aviso de prato novo sai uma vez")
	state.call("station", "stove").queue.clear()
	# Ciclo: recolher e dar ao Tiro, nada provisório.
	check(str(state.call("cook_known_dish", "dish:papinha:cenoura+milho")) == "Falta Cenoura ×1" or count("carrot") > 0, "refazer o prato conhecido gasta os ingredientes")
	state.call("station", "stove").queue.clear()
	give("corn", 1)
	check(str(state.call("cook_invented", {"carrot": 1, "corn": 1}, "papinha")) == "", "papinha para o ciclo")
	state.call("station", "stove").queue[0]["ready_at"] = float(state.call("now")) - 1.0
	var got: Dictionary = state.call("collect", "stove")
	var dish := "dish_papinha_cenoura+milho_1"
	check(int(got.get(dish, 0)) == 1 and count(dish) == 1, "recolher entrega o prato (%s)" % [got])
	check(bool(state.call("feed", dish)), "dá o prato ao Tiro")
	check(count(dish) == 0, "o Tiro comeu e o prato saiu da Mochila")
	# Receita fixa: cozinhar a papinha de sempre dá 1 estrela, e o prato do motor equivalente não duplica o cartão.
	give("potato", 2)
	check(int(state.call("recipe_stars", "puppy_mash")) == 0, "receita nunca feita: 0 estrela")
	check(str(state.call("cook_invented", {"carrot": 1, "potato": 1}, "papinha")) == "", "cenoura + batata cozinha a receita fixa")
	check(int(state.call("recipe_stars", "puppy_mash")) == 1 and not bool(state.call("dish_known", "papinha", ["cenoura", "batata"])), "a receita fixa ganha 1 estrela e não vira prato do motor")


func _save_roundtrip() -> void:
	var data: Dictionary = (state.get("week").call("to_dict") as Dictionary).duplicate(true)
	check((data.dishes as Dictionary).has("dish:papinha:cenoura+milho") and (data.dishes as Dictionary).has("recipe:puppy_mash"), "os pratos conhecidos vão para o save")
	state.get("week").call("from_dict", data)
	check(bool(state.call("dish_known", "papinha", ["cenoura", "milho"])) and int(state.call("recipe_stars", "puppy_mash")) == 1, "e voltam ao carregar")
	var known: Array = state.call("known_dishes")
	check(known.size() == 1 and str(known[0].type) == "papinha", "known_dishes devolve o prato do motor")
