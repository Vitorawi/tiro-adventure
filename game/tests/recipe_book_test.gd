extends SceneTree

const LakePlay := preload("res://tests/helpers/lake_play.gd")
const Fill := preload("res://tests/helpers/recipe_book_fill.gd")
## E11: regras, origens pelas ações reais e toque na interface. --screenshots usa a resolução da janela.

var state: Node
var database: Node
var main: Node
var inventory: RefCounted
var events: Node
var rules: Script
var failures := 0
var clock := 1791936000.0
var screenshots := false
var finds_seen := 0


func _initialize() -> void:
	screenshots = "--screenshots" in OS.get_cmdline_user_args()
	create_timer(100).timeout.connect(func() -> void:
		push_error("RECIPE BOOK: tempo excedido")
		quit(1))
	_run.call_deferred()


func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("RECIPE BOOK: " + label)


func day(number: int, hour: int = 19) -> void:
	state.call("dev_week_goto", number)
	state.call("dev_content_day", number)
	state.call("dev_week_hour", hour)
	state.call("update_week")


func reset() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_set_phase", "puppy")
	state.call("_grant_upgrade", "stove")
	state.call("_mark_all_seen")
	inventory = state.get("inventory")
	inventory.call("from_dict", {})
	finds_seen = 0


func key_for(type: String, ingredients: Array) -> String:
	return str(state.call("dish_key", type, ingredients))


func make(type: String, items: Array, stars: int = 1, together: bool = false) -> Dictionary:
	state.call("dev_chef_points", 0)  # os tempos e brindes dos testes não dependem das habilidades do cozinheiro
	for item: String in items:
		inventory.call("add", item, 1)
	var reason: String = state.call("cook_dish", type, items, stars, together)
	check(reason == "", "preparo %s: %s" % [items, reason])
	var queue: Array = state.call("station", "stove").queue
	if queue.is_empty():
		return {}
	var job: Dictionary = queue.back().job
	state.call("dev_finish_timers")
	state.call("collect", "stove")
	return job


func test_mastery() -> void:
	reset()
	day(2)
	var key := key_for("papinha", ["cenoura", "milho"])
	check(state.call("recipe_book_state", key) == "desconhecida", "estado desconhecida")
	for i in 6:
		var job := make("papinha", ["carrot", "corn"])
		check(int(job.get("dish", {}).get("stars", 0)) == 1, "nova sai com uma estrela")
	check(state.call("recipe_book_state", key) == "descoberta", "estado descoberta")
	check(state.call("recipe_mastery", key).name == "Praticada", "seis pontos")
	var result := make("papinha", ["carrot", "corn"])
	check(int(result.dish.stars) == 2 and float(result.seconds) == 300.0, "praticada na fila: 2 estrelas e tempo cheio")
	check(state.call("feed", str(result.output)), "serve o prato")
	check(state.call("recipe_book_state", key) == "provada", "estado provada")
	for i in 3:
		result = make("papinha", ["carrot", "corn"], 9, true)
		check(int(result.dish.stars) == 3 and is_equal_approx(float(result.seconds), 75.0), "junto vale 3 pontos, limita estrelas e corta 75%")
	check(state.call("recipe_book_state", key) == "dominada", "estado dominada")
	check(state.call("recipe_mastery", key).until_gift == 4, "contador começa em quatro")
	# Drena o estoque acumulado para também conferir a entrega de duas porções do mesmo item.
	inventory.call("from_dict", {})
	for i in 4:
		result = make("papinha", ["carrot", "corn"])
		check(float(result.seconds) == 225.0 and int(result.dish.stars) == 2, "75% do tempo e duas estrelas na fila dominada")
		check(int(result.qty) == (2 if i == 3 else 1), "brinde determinístico a cada quatro")
	check(inventory.count(str(result.output)) == 5, "porção adicional chega à Mochila")
	for i in 4:
		make("papinha", ["carrot", "corn"], 3, true)
	check(state.call("recipe_mastery", key).name == "Especialidade", "trinta pontos")
	state.call("dev_chef_points", 25)
	check(state.call("chef_info").name == "Aprendiz" and state.call("station_slots", "stove") >= 3, "nível de cozinheiro libera terceira vaga")
	var first := make("papinha", ["carrot", "corn"])
	var second := make("papinha", ["carrot", "corn"], 3, true)
	check(float(first.seconds) == 150 and int(first.dish.stars) == 3, "especialidade na fila: metade do tempo e três estrelas")
	check(int(first.qty) == 1 and int(second.qty) == 2, "brinde a cada dois pela fila ou junto")
	var saved: Dictionary = state.call("to_dict")
	state.call("from_dict", saved)
	inventory = state.get("inventory")
	check(state.call("recipe_mastery", key).score == 30 and state.call("recipe_book_state", key) == "dominada", "maestria volta do save")


func test_stock_and_day() -> void:
	reset()
	day(2)
	var made := make("papinha", ["carrot", "corn"])
	make("papinha", ["carrot", "pumpkin"])
	inventory.call("add", "carrot", 2)
	inventory.call("add", "corn", 1)
	var rows: Array = state.call("recipe_book_rows", ["cenoura"])
	check(rows.size() == 2 and int(rows.front().missing) == 0 and int(rows.back().missing) == 1, "filtra pela Mochila e ordena pelo que falta")
	rows = state.call("recipe_book_rows", ["cenoura", "milho"])
	check(rows.size() == 1 and "milho" in rows[0].ingredients, "interseção dos ingredientes")
	check(state.call("recipe_ingredient_day").is_empty(), "ingrediente do dia começa no terceiro dia")
	day(3)
	var daily: Dictionary = state.call("recipe_ingredient_day")
	check(daily.get("id") == "abobora" and "recipe_ingredient" in state.call("routine_ids", "daily"), "ingrediente entra nas Diárias")
	make("papinha", ["carrot", "pumpkin"])
	check(state.call("routine_value", "daily", "recipe_ingredient") == 0, "repetir prato não cumpre a diária")
	make("papinha", ["pumpkin", "corn"])
	var coins: int = state.get("coins")
	check(state.call("claim_routine", "daily", "recipe_ingredient") == "" and int(state.get("coins")) == coins + 20, "prato inédito paga as moedas em dobro")
	check(state.call("claim_routine", "daily", "recipe_ingredient") != "", "diária só paga uma vez")
	var saved: Dictionary = state.call("to_dict")
	state.call("from_dict", saved)
	inventory = state.get("inventory")
	check(state.call("recipe_ingredient_day") == daily and state.call("routine_claimed", "daily", "recipe_ingredient"), "ingrediente e recibo persistem")
	day(4, 9)
	check(state.call("recipe_ingredient_day").is_empty(), "dia alternado sem desafio")
	day(5, 9)
	check(state.call("recipe_ingredient_day").get("id") != daily.id and state.call("routine_value", "daily", "recipe_ingredient") == 0, "renova ingrediente e progresso")
	check(not made.is_empty(), "prato de teste criado")


func test_ingredient_sources() -> void:
	reset()
	day(2)
	check(state.call("buy_shop_item_error", "week_rice") == "Continue a História", "arroz respeita o dia")
	day(3)
	state.set("coins", 100)
	check(state.call("buy_shop_item", "week_rice") == "" and inventory.count("rice") == 1, "arroz vem da banca")
	check(state.call("buy_shop_item", "week_zucchini_seed") == "", "semente de abobrinha na banca")
	check(state.call("buy_shop_item", "week_zucchini_seed") != "", "semente permanente é compra única")
	check(state.call("plant", 0, "zucchini") == "", "semente abre o canteiro")
	state.call("dev_finish_timers")
	check(int(state.call("harvest", 0).get("items", {}).get("zucchini", 0)) >= 3 or inventory.count("zucchini") >= 3, "colheita de abobrinha disponível")
	day(4)
	check(state.call("buy_shop_item", "week_sweet_potato_seed") == "" and state.call("plant", 0, "sweet_potato") == "", "muda de batata-doce libera antes da escritura")
	day(5)
	check(state.call("buy_shop_item", "week_watermelon_seed") == "" and state.call("plant", 1, "watermelon") == "", "carroça vende a semente da melancia")


func catch_fish() -> void:
	inventory.call("add", "bait_worm", 1)
	var out: Dictionary = LakePlay.fish(state, {"bait": "bait_worm", "force": {"caught": true}})
	check(str(out.error) == "" and bool(out.get("caught", false)), "pesca na lagoa: " + str(out.error))


## Fecha uma caixa do Feirante com uma solução de verdade.
func close_box() -> void:
	var box_rules: Object = load("res://scripts/state/box_rules.gd")
	var dish_rules: Object = load("res://scripts/state/dish_rules.gd")
	var week: Object = state.get("week")
	var order: Dictionary = state.call("box_view")
	check(not order.is_empty(), "a caixa do Feirante está aberta")
	for dish: Dictionary in box_rules.call("plan", week.get("box").order, {}, {}, {}, int(week.get("box").order.day)):
		var item: String = dish_rules.call("make_id", dish.t, dish.it, 1)
		inventory.call("add", item, 1)
		check(state.call("box_put", item) == "", "prato na caixa: " + item)
	check(not (state.call("box_send") as Dictionary).has("error"), "caixa fechada")
	state.call("box_open_gift")


func test_secrets() -> void:
	var secrets: Dictionary = database.get("recipe_book").secrets
	reset()
	day(6)
	state.call("dev_give_rod", "bamboo_rod")
	state.call("_grant_upgrade", "chicken_coop")
	state.call("dev_add_coins", 100)
	check(state.call("buy_animal", "chicken_white") == "", "primeira galinha (o galinheiro nasce vazio)")
	check(state.call("recipe_secret", "curau_do_tiro").state == "desconhecida", "segredo inicial")
	state.call("talk_to", "bloblo")
	check(state.call("recipe_secret", "curau_do_tiro").state == "pista", "vovó dá pista")
	for i in 3:
		catch_fish()
	check(state.call("recipe_secret", "sopinha_do_pescador").pieces.size() == 2 and state.call("recipe_secret", "risotinho_do_lago").pieces.size() == 1, "páginas da lagoa garantidas nas três primeiras pescas")
	for i in 2:
		inventory.call("add", "corn", 4)
		var error: String = state.call("cook", "eggs")
		check(error == "", "alimenta as galinhas: " + error)
		state.call("dev_finish_timers")
		check(int(state.call("collect", "chicken_coop").get("egg", 0)) > 0, "página ao recolher ovos")
	for item: String in ["apple", "banana"]:
		check(state.call("harvest_orchard", item) == "", "página ao colher " + item)
	for i in 16:
		state.call("dev_spawn_finds")
		var dug: Dictionary = state.call("dig", "farm")
		check(not dug.is_empty(), "montinho %d cavado" % [i + 1])
	# A pista do Feirante vem na terceira caixa fechada.
	state.get("progress").seen["npc_intro:merchant"] = true
	for i in 3:
		close_box()
	check(finds_seen == 12, "12 cartões, um por pedaço garantido")
	for id: String in secrets:
		var secret: Dictionary = state.call("recipe_secret", id)
		check(secret.pieces.size() == 3 and secret.state == "descoberta", "três partes revelam " + id)
		check(state.call("dish_record", secret.key).get("source") == "pieces", "origem registrada")
	day(6)
	var before: int = state.get("progress").call("stat", "dishes_known")
	for def: Dictionary in database.get("dishes").named:
		if not secrets.has(str(def.id)):
			continue
		var picks := {}
		for ingredient: String in def.ingredients:
			var item: String = rules.call("main_item", ingredient)
			inventory.call("add", item, 1)
			picks[item] = int(picks.get(item, 0)) + 1
		check(state.call("cook_invented", picks, def.type) == "", "Inventar a combinação de " + str(def.name))
		state.call("dev_finish_timers")
		state.call("collect", "stove")
	check(state.get("progress").call("stat", "dishes_known") == before, "Inventar depois das páginas não repete descoberta")
	var save: Dictionary = state.call("to_dict")
	state.call("from_dict", save)
	inventory = state.get("inventory")
	check(state.call("recipe_secret", "curau_do_tiro").pieces.size() == 3, "páginas persistem")
	reset()
	day(6)
	for def: Dictionary in database.get("dishes").named:
		if not secrets.has(str(def.id)):
			continue
		var picks := {}
		for ingredient: String in def.ingredients:
			var item: String = rules.call("main_item", ingredient)
			inventory.call("add", item, 1)
			picks[item] = int(picks.get(item, 0)) + 1
		check(state.call("recipe_secret", def.id).state == "desconhecida", "nome escondido até Inventar")
		check(state.call("cook_invented", picks, def.type) == "", "Inventar revela " + str(def.name))
		state.call("dev_finish_timers")
		state.call("collect", "stove")
		var secret: Dictionary = state.call("recipe_secret", def.id)
		check(secret.state == "descoberta" and secret.pieces.is_empty() and state.call("dish_record", secret.key).get("source") == "invent", "mesma chave com origem Inventar")
	var known: int = state.get("progress").call("stat", "dishes_known")
	# Repete a coleta pelos mesmos gatilhos já validados acima, em ordem inversa.
	for source: String in ["dig", "fish", "eggs", "orchard", "cart"]:
		for i in int({"dig":16, "fish":3, "eggs":2, "orchard":2, "cart":3}[source]):
			state.call("_recipe_source", source)
	check(state.get("progress").call("stat", "dishes_known") == known and finds_seen == 12, "páginas depois de Inventar também são idempotentes")


func test_wish() -> void:
	reset()
	day(6)
	state.call("_grant_upgrade", "sofa")
	state.call("dev_unlock_everything")
	var tasted := make("papinha", ["potato", "egg"])
	var same_flavor := make("papinha", ["potato", "zucchini"])
	var different_flavor := make("papinha", ["carrot", "pumpkin"])
	var different_quality: String = rules.call("make_id", "papinha", ["batata", "ovo"], 3)
	check(state.call("feed", str(tasted.output)), "Tiro provou a primeira receita")
	inventory.call("add", different_quality, 1)
	var flavor: String = state.call("dish_info", str(same_flavor.output)).taste
	state.get("wishes").current = {"id": "recipe_novelty", "item": flavor, "period": "test", "since": clock, "progress": 0}
	check(state.call("wishes_open"), "desejos abertos")
	check(state.call("wish_wants_item", str(same_flavor.output)), "prato inédito do sabor pedido aceito")
	check(not state.call("wish_wants_item", different_quality), "outra qualidade da receita já provada não vale")
	check(not state.call("wish_wants_item", str(different_flavor.output)), "outro sabor não vale")
	check(state.call("fulfill_wish", {}, different_quality) != "" and state.call("wish_id") == "recipe_novelty", "recusa não consome o desejo")
	check(state.call("fulfill_wish", {}, str(same_flavor.output)) == "" and int(state.get("progress").call("stat", "wish:recipe_novelty")) == 1, "novidade atende pelo fluxo de servir")


func pause(seconds: float = 0.20) -> void:
	await create_timer(seconds).timeout


func node(id: String) -> Control:
	return main.find_child(id, true, false) as Control


func touch(id: String) -> void:
	var control := node(id)
	check(control != null and control.is_visible_in_tree(), "controle " + id)
	if control == null:
		return
	# A rolagem do livro é o CookScroll: o filho direto do conteúdo é o que precisa aparecer.
	var child: Control = control
	while child.get_parent() != null and not (child.get_parent().get_parent() is CookScroll):
		child = child.get_parent() as Control
		if child == null:
			break
	if child != null and child.get_parent() != null and child.get_parent().get_parent() is CookScroll:
		(child.get_parent().get_parent() as CookScroll).scroll_to_show(Rect2(child.position, child.size), false)
		await pause(0.1)
	var point := control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(event, true)
	await pause()


func shot(name: String) -> void:
	if not screenshots:
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/e11_livro")
	DirAccess.make_dir_recursive_absolute(folder)
	check(frame.save_png(folder.path_join("%dx%d_%s.png" % [frame.get_width(), frame.get_height(), name])) == OK, "captura " + name)


func clear_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var layer: Node = main.get(member)
		layer.call("hide")
	main.set("_modal_queue", [] as Array[Callable])


## Os cinco títulos de cada tipo: contam pratos diferentes, uma vez só, e alguns entregam uma receita secreta.
func test_titles() -> void:
	reset()
	var titles: Script = load("res://scripts/state/recipe_titles.gd")
	check((titles.call("problems") as Array).is_empty(), "títulos coerentes: %s" % [titles.call("problems")])
	check([0, 1, 4, 5, 29, 30, 59, 60].map(func(n: int) -> int: return titles.call("level", "papinha", n)) == [0, 1, 1, 2, 3, 4, 4, 5], "metas da papinha")
	check(int(titles.call("left", "papinha", 29)) == 1 and int(titles.call("left", "papinha", 60)) == 0, "quanto falta")
	Fill.setup(state, {"papinha": 29})
	inventory = state.get("inventory")
	var ups: Array = []
	var heard := func(type: String, level: int) -> void: ups.append([type, level])
	events.recipe_title_up.connect(heard)
	state.call("sync_recipe_titles")
	check(ups.is_empty() and (state.call("recipe_made", "papinha") as Dictionary).size() == 29, "abrir o livro não avisa os títulos que já tinha")
	var gift := key_for("papinha", ["batata_doce", "ovo", "leite"])
	check((state.call("dish_record", gift) as Dictionary).is_empty(), "a receita do Chef ainda não veio")
	var before := (state.get("week").dishes as Dictionary).size()
	make("papinha", ["carrot", "carrot"])
	check(ups == [["papinha", 4]], "trigésima papinha dá o Chef: %s" % [ups])
	check(str(state.call("dish_record", gift).get("source", "")) == "title" and (state.get("week").dishes as Dictionary).size() == before + 2, "e a receita secreta dele")
	check((state.call("recipe_made", "papinha") as Dictionary).size() == 30, "a receita ganha só conta depois de feita")
	await process_frame
	var shelf: Dictionary = load("res://scripts/ui/recipe_book/book_model.gd").call("shelf", "papinha")
	check(str(shelf.ideas[0].id) == "papinha:batata_doce+ovo+leite" or shelf.ideas.any(func(dish: Dictionary) -> bool: return str(dish.key) == gift and bool(dish.open)), "ela aparece aberta entre as que faltam")
	make("papinha", ["carrot", "carrot"], 3, true)
	check(ups.size() == 1 and (state.call("recipe_made", "papinha") as Dictionary).size() == 30, "repetir não conta outra vez")
	make("papinha", ["sweet_potato", "egg", "milk"])
	check((state.call("recipe_made", "papinha") as Dictionary).size() == 31, "feita, conta")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
	state.call("from_dict", saved)
	inventory = state.get("inventory")
	make("papinha", ["potato", "zucchini"])
	check(ups.size() == 1, "o título não repete depois de salvar e abrir")
	events.recipe_title_up.disconnect(heard)


func book() -> Control:
	return node("RecipeBookScreen")


func test_ui() -> void:
	reset()
	Fill.setup(state)
	inventory = state.get("inventory")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await pause(0.6)
	clear_modals()
	load("res://scripts/ui/pet_notebook.gd").call("open", "recipes")
	await pause(0.5)
	check(book() != null, "o caderno abre o Livro")
	check(bool(main.call("hud_hidden")) and not bool(main.call("minigame_running")), "o livro cobre o HUD sem virar minijogo")
	if book() == null:
		return
	var tabs: Control = book().find_child("KitchenTabs", true, false)
	check(tabs.find_children("*", "Button", false, false).size() == 4, "a mesma barra da cozinha")
	await touch("BookType_papinha")
	check((node("TotalMade") as Label).text == str(load("res://scripts/ui/recipe_book/book_model.gd").call("total", "papinha")), "quantas papinhas já fez")
	check((node("Title_3").find_child("TitleLine", true, false) as Label).text == "29 receitas", "o título de agora diz quantas receitas tem")
	check((node("Title_4").find_child("TitleLine", true, false) as Label).text == "Falta só 1!", "o próximo diz quanto falta")
	check(node("Best_5") != null, "as cinco melhores")
	await shot("01_abertura")
	await touch("BookSeeAll")
	var spread: Object = book().get("pages").get("spread")
	check(int(book().get("at")) == 1 and (spread.get("cells") as Dictionary).size() == 24, "Ver todas: 24 pratos na folha (%d)" % (spread.get("cells") as Dictionary).size())
	await touch("BookNext")
	check(int(book().get("at")) == 2, "a seta vira a folha")
	await touch("BookIng_ovo")
	spread = book().get("pages").get("spread")
	check(book().get("items") == ["ovo"] and (spread.get("cells") as Dictionary).keys().all(func(id: String) -> bool: return "ovo" in id), "o ingrediente filtra")
	var known := ""
	var hidden := ""
	for id: String in spread.get("cells"):
		if bool(spread.get("cells")[id].get_meta("known")): known = id
		elif hidden == "": hidden = id
	check(known != "" and hidden != "", "a folha tem feitos e a lápis")
	await touch(str(spread.get("cells")[hidden].name))
	check((node("BookDishName") as Label).text == "Que prato é esse?" and node("BookInvent") != null and node("BookQueue") == null, "o que falta não entrega a receita")
	await touch("BookBack")
	check(str(book().get("dish_id")) == "" and book().get("items") == ["ovo"], "voltar devolve a folha do filtro")
	await touch(str(book().get("pages").get("spread").get("cells")[known].name))
	var made: int = (load("res://scripts/ui/recipe_book/book_model.gd").call("find", known) as Dictionary).made
	var queue: int = state.call("station", "stove").queue.size()
	await touch("BookQueue")
	check(state.call("station", "stove").queue.size() == queue + 1, "Cozinhar põe no fogão")
	check((node("BookDishMade") as Label).text == "Feita %d vezes" % (made + 1), "e a conta anda na página")
	await shot("03_receita")
	await touch("BookCookTogether")
	await pause(1.0)
	var together: Node = main.find_child("CookTogether", true, false)
	check(together != null, "da página da receita ao Cozinhar junto")
	if together != null:
		together.call("cancel")
	await pause(0.4)
	# Pela cozinha: ela fica por baixo, e o botão de baixo volta para ela.
	var kitchen: Node = load("res://scripts/ui/cook_panel.gd").call("current")
	check(kitchen != null, "o Junto abriu a cozinha")
	if kitchen != null:
		await touch("BookTab")
		await pause(0.4)
		check(book() != null and not (kitchen as Control).visible, "o Livro cobre a cozinha")
		Fill.make(state, "mingau", ["arroz", "banana"], 1, 1)
		events.state_changed.emit()
		await pause(0.4)
		var shown: int = state.call("recipe_shown", "mingau")
		check(shown == 2, "prato de outro tipo espera a visita dele (%d)" % shown)
		await touch("BookType_mingau")
		check(int(state.call("recipe_shown", "mingau")) == 3, "a visita mostra o prato novo uma vez só")
		(book().find_child("InventHalf", true, false) as Button).pressed.emit()
		await pause(0.5)
		check(book() == null and (kitchen as Control).visible and bool(kitchen.get("invent_mode")), "Inventar volta à cozinha, já na panela")
		await touch("BookTab")
		await pause(0.3)
		(book().find_child("CloseButton", true, false) as Button).pressed.emit()
		await pause(0.5)
		check(book() == null and load("res://scripts/ui/cook_panel.gd").call("current") == null, "Sair fecha os dois")
		check(not bool(main.call("hud_hidden")) and (main.get_node("Layout/Screens") as Control).visible, "e devolve o jogo")
	load("res://scripts/ui/pet_notebook.gd").call("open", "recipes:secrets")
	await pause(0.5)
	check(book() != null, "abre pelas receitas secretas")
	(load("res://scripts/ui/recipe_book_panel.gd") as GDScript).call("close_current", true)
	await pause()
	clear_modals()
	# Pedaço solto e receita completa são só avisos: nenhum cartão prende a tela.
	state.call("_recipe_source", "eggs")
	await pause(0.5)
	check(main.find_child("RecipePieceCard", true, false) == null, "pedaço solto não abre cartão")
	for i in 12:
		state.call("_recipe_source", "dig")
	state.call("_recipe_source", "orchard")
	await pause(0.5)
	check(main.find_child("RecipePieceCard", true, false) == null, "receita completa também é só um aviso (sem cartão)")
	await shot("05_achado")


func _run() -> void:
	if not screenshots:
		root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	database = root.get_node("Database")
	load("res://tests/helpers/old_day_rules.gd").new().apply(database)
	events = root.get_node("Events")
	var saver := root.get_node("SaveManager")
	events.state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	state.set_script(load("res://tests/friend_clock.gd"))
	state.set("test_time", clock)
	rules = load("res://scripts/state/dish_rules.gd")
	events.recipe_piece_found.connect(func(_id: String, _count: int) -> void: finds_seen += 1)
	Motion.reduced = true
	if not screenshots:
		test_mastery()
		test_stock_and_day()
		test_secrets()
		test_ingredient_sources()
		test_wish()
		await test_titles()
	await test_ui()
	print("RECIPE BOOK TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(int(failures > 0))
