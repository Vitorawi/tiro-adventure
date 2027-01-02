extends SceneTree
## Almanaque dos peixes: abre, cada nível de conhecimento, todos os peixes e lendas sem texto cortado,
## virar a folha por gesto real e pelas setas, novidade, fechar devolve HUD e abas, o caderninho leva à página.
## --headless --path game -s res://tests/fish_almanac_test.gd

var state: Node
var main: Control
var setup: GDScript
var book: GDScript
var failures := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(150).timeout.connect(func() -> void:
		push_error("ALMANAQUE: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("ALMANAQUE: " + message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func _almanac() -> Node:
	return book.call("current")


func _find(node_name: String) -> Control:
	var page: Control = null
	for child in _almanac().find_child("Leaf", true, false).get_children():
		if child is Control:
			page = child
	return page if node_name == "" else _almanac().find_child(node_name, true, false) as Control


func _layout(label: String) -> void:
	for problem: String in setup.call("problems", _almanac(), Vector2(root.size)):
		check(false, label + ": " + problem)


func _mouse(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func _drag(from: Vector2, to: Vector2) -> void:
	_mouse(from, true)
	for i in range(1, 7):
		var event := InputEventMouseMotion.new()
		event.position = from.lerp(to, i / 6.0)
		event.global_position = event.position
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(event, true)
		await process_frame
	_mouse(to, false)
	await create_timer(0.4).timeout


func _tap(node_name: String) -> void:
	var control := _find(node_name)
	check(control != null, "alvo existe: " + node_name)
	if control == null:
		return
	var at := control.get_global_rect().get_center()
	_mouse(at, true)
	_mouse(at, false)
	await frames(4)


func _page_id() -> String:
	return str(_almanac().get("page_id"))


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	setup = load("res://tests/helpers/almanac_setup.gd")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await frames(10)
	for member: String in ["_celebration", "_welcome", "_growth_ceremony", "_walk_result"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])
	book = load("res://scripts/ui/fish_almanac.gd")

	await _index_and_levels()
	await _all_pages()
	await _turning()
	await _closing()
	await _from_notebook()
	print("FISH ALMANAC TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _index_and_levels() -> void:
	book.call("open", main)
	await frames(6)
	check(_almanac() != null and _page_id() == "", "abre no índice")
	check(bool(main.call("hud_hidden")) and not bool(main.call("tabs_hidden")), "esconde o HUD e deixa o menu do jogo")
	check(_find("AlmanacIndex_raso") != null, "índice do Raso")
	_layout("índice vazio")
	var card := _find("AlmanacCard_fish_lambari")
	check(card != null and int(card.get_meta("level")) == 0 and str(card.find_child("Caption", false, false).text) == "???", "nível 0: sombra e ???")
	check(card.find_child("NewDot", false, false) == null, "nível 0 sem ponto")
	for tab: String in ["meio", "fundo", "lendas", "raso"]:
		await _tap("AlmanacTab_" + tab)
		check(_find("AlmanacIndex_" + tab) != null, "marcador " + tab)
		_layout("índice " + tab)
	for level in 4:
		setup.call("know", state, "fish_cara", level, 15.0, 3, 1)
		await _show("fish_cara")
		var label := "nível %d" % level
		_layout(label)
		check((_find("FishName") as Label).text == ("???" if level == 0 else "Cará"), label + ": nome")
		check((_find("AlmanacSpeech") != null) == (level >= 1), label + ": balão")
		if level >= 1:
			check(((_find("Says") as Label).text == "Posso voltar para casa?") == (level >= 2), label + ": fala só depois de pegar")
		check(_find("Take_bait").has_meta("on_tap") == (level >= 1), label + ": o que levar")
		check((_find("Trick") != null) == (level >= 1), label + ": truques")
		check((_find("Fact") != null) == (level >= 2), label + ": curiosidade")
		check((_find("Marker") != null) == (level >= 2), label + ": marca do recorde")
		check((_find("AlmanacStamp") != null) == (level >= 3), label + ": carimbo")
		check(bool(_almanac().find_child("HeroFish", true, false).get_meta("dark")) == (level < 1), label + ": sombra só antes de aparecer")
	await _by_attempt()
	setup.call("know", state, "fish_cara", 3, 15.0, 3, 1)
	await _show("fish_cara")
	# O que levar: toque mostra nome e onde conseguir.
	await _tap("Take_bait")
	check(_find("WherePop") != null and "vovó" in (_find("WherePop").find_child("Text", false, false) as Label).text, "onde conseguir a isca")
	_layout("balão de onde conseguir")
	await _tap("AlmanacNote")
	check(_find("WherePop") == null, "o próximo toque fecha o balão")


## A página abre pelo que se vê e tenta: visto, tentado, escapou.
func _by_attempt() -> void:
	setup.call("know", state, "fish_cara", 0)
	var met: Dictionary = state.get("fishing").met
	met.erase("fish_cara")
	await _show("fish_cara")
	check((_find("FishName") as Label).text == "???" and _find("Trick") == null and "minhoca" in (_find("Nick") as Label).text, "nunca visto: sombra, mas diz o fundo e a isca")
	state.call("note_fish_sighted", "fish_cara")
	await _show("fish_cara")
	check((_find("FishName") as Label).text == "Cará" and _find("CallCard").find_child("Trick", true, false) != null, "visto: nome e Para chamar")
	check(_find("FightCard").find_child("Trick", true, false) == null, "visto: sem Para vencer")
	_layout("só visto")
	state.call("note_fish_tried", "fish_cara")
	await _show("fish_cara")
	check(_find("FightCard").find_child("Trick", true, false) != null, "tentado: Para vencer")
	_layout("tentado")
	met["fish_cara"]["lost"] = 1
	met["fish_cara"]["why"] = "red"
	await _show("fish_cara")
	check(_find("LastTime") != null and "tire o dedo" in (_find("LastTime") as Label).text.to_lower(), "escapou: o motivo de verdade")
	_layout("escapou")
	met.erase("fish_cara")


func _show(id: String) -> void:
	_almanac().call("show_page", id)
	await frames(4)


func _all_pages() -> void:
	(root.get_node("Database").get("meals").secret as Dictionary)["active"] = true  # as páginas do pedido dourado continuam prontas; desligadas, quem confere é o secret_stew_test
	var list: Array = book.call("entries")
	check(list.size() == 22, "22 páginas (18 + dourado + 3 lendas): %d" % list.size())
	for round_level: int in [1, 3]:
		for entry: Dictionary in list:
			var id := str(entry.id)
			if str(entry.kind) == "legend":
				setup.call("legend", state, id, mini(2, round_level))
			else:
				setup.call("know", state, id, round_level, float(root.get_node("Database").get("fishing").fish[id].cm[1]), 12, 2)
			await _show(id)
			_layout(id + " nível %d" % round_level)
			for node: Node in _almanac().find_children("Tip", "Label", true, false):
				check((node as Label).get_line_count() <= 3, "%s: truque em até 3 linhas: %s" % [id, (node as Label).text])


func _turning() -> void:
	setup.call("know", state, "fish_lambari", 2, 10.0, 1)
	setup.call("know", state, "fish_barrigudinho", 2, 4.0, 1)
	state.get("progress").seen.erase("almanac:fish_barrigudinho:2")
	await _show("fish_lambari")
	check(_find("PagePrev") == null and _find("PageNext") != null, "primeira página só avança")
	check(bool(book.call("is_new", "fish_barrigudinho")), "vizinho é novidade")
	await _drag(Vector2(250, 250), Vector2(80, 255))
	check(_page_id() == "fish_barrigudinho", "arrastar para a esquerda vira: " + _page_id())
	check(not bool(book.call("is_new", "fish_barrigudinho")), "abrir a página tira a novidade")
	await _drag(Vector2(80, 250), Vector2(280, 245))
	check(_page_id() == "fish_lambari", "arrastar para a direita volta: " + _page_id())
	await _drag(Vector2(200, 250), Vector2(170, 252))
	check(_page_id() == "fish_lambari", "arrasto curto volta ao lugar")
	await _tap("PageNext")
	await create_timer(0.4).timeout
	check(_page_id() == "fish_barrigudinho", "seta avança")
	await _tap("PagePrev")
	await create_timer(0.4).timeout
	check(_page_id() == "fish_lambari", "seta volta")
	await _show("fish_mandi")
	await _tap("PageNext")
	await create_timer(0.4).timeout
	check(_page_id() == "fish_carp", "do último do Raso segue para o Meio")
	var tabs: Control = _almanac().find_child("AlmanacTab_meio", true, false)
	check(bool(tabs.get_meta("selected")), "o marcador acompanha")
	await _tap("AlmanacBack")
	check(_page_id() == "" and _find("AlmanacIndex_meio") != null, "voltar leva ao índice do fundo")


func _closing() -> void:
	var closed := [0]
	book.call("open", main, "fish_carp", func() -> void: closed[0] += 1)
	await frames(4)
	check(_page_id() == "fish_carp", "abre direto na página")
	await _tap("AlmanacBack")
	check(_page_id() == "" and closed[0] == 0, "a seta da página leva ao índice")
	await _tap("AlmanacClose")
	check(_almanac() == null and closed[0] == 1, "a seta do índice fecha e avisa uma vez")
	check(not bool(main.call("hud_hidden")) and not bool(main.call("tabs_hidden")), "HUD e abas voltam")
	book.call("open", main)
	await frames(4)
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key, true)
	await frames(4)
	check(_almanac() == null and not bool(main.call("hud_hidden")), "Esc fecha")


func _from_notebook() -> void:
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.call("give_rod", "bamboo_rod")
	load("res://scripts/ui/pet_notebook.gd").call("open", "collection:fish")
	await frames(10)
	await create_timer(1.0).timeout
	var notebook := main.find_child("NotebookScreen", true, false)
	var card: Button = notebook.find_child("AlmanacBook", true, false) if notebook != null else null
	check(card != null, "a Lagoa do Caderninho mostra o livro dos peixes")
	if card == null:
		return
	card.pressed.emit()
	await frames(4)
	check(_almanac() != null and _page_id() == "", "o cartão abre o almanaque")
	book.call("close")
	load("res://scripts/ui/codex_sections.gd").call("fish_open", "fish_lambari")
	await frames(4)
	check(_almanac() != null and _page_id() == "fish_lambari", "abrir um peixe abre a página dele")
	book.call("close")
	await frames(3)
