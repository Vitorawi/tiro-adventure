extends SceneTree
## Capítulo 13 inteiro pela interface (toques reais nos botões do guia, no Ir, no Para crescer, na bandeja da Pipoca e no
## menu de passeios): Rumo ao Aventureiro (falas ×3) -> a Pipoca -> Brincar junto -> Um petisco para a Pipoca (Dar petisco,
## primeiro coração) -> Fala -> Rua das flores (cada caminho tem o seu nível) -> o capítulo 14 começa no Fred.
##   godot --headless --path game -s res://tests/praca_ch13_test.gd

const Talk := preload("res://tests/helpers/talk.gd")

const T0 := 1791957600.0
const DT := 1.0 / 30.0
const ORDER := ["park_goal", "park_pipoca", "park_duo", "park_treat", "park_talk", "park_flowers"]

var failures := 0
var state: Node
var db: Node
var main: Control
var leash: GDScript
var places: GDScript
var chapters: Array[int] = []
var label := "PRACA CH13"


func _initialize() -> void:
	_run.call_deferred()
	create_timer(420.0).timeout.connect(func() -> void:
		push_error(label + ": tempo excedido")
		quit(1))


## Gancho das capturas (praca_ch13_shots.gd): chamado a cada parada do guia, depois da conferência.
func _shot(_name: String) -> void:
	pass


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(label + ": " + message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func _progress() -> RefCounted:
	return state.get("progress")


func _main() -> String:
	return str(_progress().call("current_main_quest"))


func _stat(key: String) -> int:
	return int(_progress().call("stat", key))


func _quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])
	# O toque que pega os prêmios que esperam (a faixa dourada chega na M1b).
	state.call("take_prizes")
	state.call("open_chapter_box")


func game() -> Control:
	return leash.call("running") as Control


func step(walk: Control, seconds: float = DT) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)
	walk.call("tick", seconds)


func _rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").needs["hunger"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


## Espera o guia apresentar o passo `n` da lição `id` (ele reavalia a cada 0,08 s de relógio de verdade).
func _wait_guide(id: String, n: int, tries: int = 80) -> Node:
	var guide := main.find_child("WeekTutorial", true, false)
	for i in tries:
		if guide != null and guide.visible and str(guide.get("active")) == id and int(guide.get("step")) == n:
			await create_timer(0.3).timeout  # a mão e o balão assentam
			return guide
		await create_timer(0.1).timeout
	check(false, "o guia não chegou em %s passo %d (ativo: %s %s)" % [id, n, str(guide.get("active")) if guide != null else "?", str(guide.get("step")) if guide != null else "?"])
	return null


## O guia está de pé e o alvo e o balão cabem na tela, sem o balão cobrir o alvo.
func _guide_ok(guide: Node, name: String) -> void:
	if guide == null or not guide.visible:
		return  # a lição já saiu (a pessoa abriu o que ela pedia)
	var view := root.get_visible_rect()
	var anchor: Rect2 = guide.get("_anchor_rect")
	check(anchor.has_area() and view.encloses(anchor.grow(-1.0)), "%s: alvo visível dentro da tela (%s)" % [name, anchor])
	if not (main.get("_hud").next_step.get("_voice") as Dictionary).is_empty():
		return  # a frase está na faixa do topo: não há balão a conferir
	var steps: Array = guide.get("_shown").get("steps", [])
	if int(guide.get("step")) in range(steps.size()) and bool(steps[int(guide.get("step"))].get("mute", false)):
		await _shot(name)
		return  # o botão já diz tudo: só a mãozinha
	var host := guide.call("_host_on_screen") as Control
	if host != null:  # a tela tem quem fale (banca, carroça, bancada, panela): a frase sai ali, e nada flutua por cima
		check(str(host.get("_guided")) != "" and not (guide.get("_hint") as Control).visible, "%s: quem fala é a própria tela" % name)
		await _shot(name)
		return
	var bubble := guide.get("_hint") as Control
	check(bubble != null and bubble.visible and view.encloses(bubble.get_global_rect().grow(-1.0)), "%s: balão dentro da tela (%s)" % [name, bubble.get_global_rect() if bubble != null else "?"])
	check(bubble == null or not bubble.get_global_rect().intersects(anchor.grow(-6.0)), "%s: o balão não cobre o alvo" % name)
	await _shot(name)


func _accept(guide: Node) -> void:
	# Sem botão: a fala de leitura segue sozinha (um aviso na mesma faixa a faz esperar).
	check(await load("res://tests/helpers/strip_player.gd").leu(self, guide), "a fala de leitura segue sozinha")


## Aperta a pílula do passo e o "Ir" do cartão, como a pessoa.
func _pill_go(lesson: String = "") -> void:
	main.call("show_screen", &"pet")  # a pílula do passo só aparece na aba do Tiro
	await create_timer(0.6).timeout
	_quiet()
	# A pílula não tem mais mão: nenhuma lição pode apontar para ela.
	var pill := main.find_child("NextStep", true, false) as Control
	var tutorial := main.find_child("WeekTutorial", true, false)
	if pill != null and tutorial != null and tutorial.visible and str(tutorial.get("active")) != "" and not _points_at_go(tutorial):
		check(not (tutorial.get("_anchor_rect") as Rect2).intersects(pill.get_global_rect()), "o guia não aponta a pílula (%s)" % lesson)
	check(await load("res://tests/helpers/strip_player.gd").ir(self, main), "a faixa tem o Ir (%s)" % lesson)
	await create_timer(0.8).timeout


func _autoplay_walk(walk: Control) -> void:
	var bot: GDScript = load("res://tests/helpers/leash_bot.gd")
	var done := {}
	var guard := 0
	while is_instance_valid(walk) and not bool(walk.get("finished")) and guard < 9000:
		guard += 1
		if str(walk.get("state")) == "walk":
			bot.call("apply_due", walk, float(walk.get("_clock")), done, [])
		step(walk)
	check(guard < 9000, "o passeio termina")


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	db = root.get_node("Database")
	leash = load("res://scripts/ui/leash_walk.gd")
	places = load("res://scripts/ui/places.gd")
	Motion.reduced = true
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(360, 780)
	state.set("test_time", T0)
	state.set("unlimited_storage", false)
	root.get_node("Events").connect("chapter_completed", func(index: int) -> void: chapters.append(index))
	await frames(2)
	_data()
	state.call("dev_start_teething")
	check(state.call("grow") == "", "cresce para Dentinhos")
	check(_progress().claimed_quests.has("growth_3_teething"), "crescer completa o passo sozinho")
	load("res://tests/helpers/strip_player.gd").calma(state)  # a coleira vem na caixinha do capítulo 11
	_finish_chapter_twelve()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(4)
	_quiet()
	await _story()
	print(label + " TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


## O capítulo 12 já feito: Praça aberta, Nina conhecida, primeiro passeio e coragem de quem terminou o capítulo.
func _finish_chapter_twelve() -> void:
	for id: String in _progress().call("main_quests", 12):
		_progress().claimed_quests[id] = true
	for id: String in ["nina_meet", "nina_walk"]:
		_progress().claimed_quests[id] = true
	for key: String in ["leash_training", "park_tour", "courage_tour", "photo_open:h_first_walk", "leash_walk", "leash_walk:park_loop", "walk:park_loop"]:
		_progress().stats[key] = 1
	_progress().stats["courage"] = 15
	_progress().stats["courage_level:1"] = 1
	state.get("park").routes["park_loop"] = 1
	state.get("park").routes["to_park"] = 1
	state.call("dev_skip_leash_hints")
	state.call("_changed")


## Os seis passos do capítulo 13, na ordem, e as lições presas à missão certa.
func _data() -> void:
	var quests: Dictionary = db.get("quests")
	var ids: Array = []
	for id: String in _progress().call("main_quests", 13):
		ids.append(id)
	check(ids == ORDER, "capítulo 13 na ordem: %s" % [ids])
	check(str(quests.park_goal.npc) == "lais" and str(quests.park_treat.npc) == "nina", "quem fala em cada passo novo")
	check(str(quests.park_goal.goals[0].key) == "growth_tour" and str(quests.park_treat.goals[0].key) == "friend_gift:pipoca", "objetivos novos por contador")
	check(int(quests.park_goal.order) < int(quests.park_pipoca.order) and int(quests.park_duo.order) < int(quests.park_treat.order) and int(quests.park_treat.order) < int(quests.park_talk.order), "ordem dos passos novos")
	check(quests.nina_trick.requirements.quests == ["park_treat"], "o Fala só começa depois do petisco")
	for id: String in ["park_goal", "park_treat"]:
		check(int(quests[id].rewards.coins) in range(10, 21), "%s: prêmio pequeno" % id)
	check(quests.park_duo.rewards.items.get("carrot_snack", 0) >= 1, "o prêmio da bolinha traz o petisco da Pipoca")
	var by_id := {}
	for lesson: Dictionary in db.get("week_tutorials"):
		by_id[str(lesson.id)] = lesson
	for pair: Array in [["growth_tour", "park_goal"], ["pipoca_treat", "park_treat"]]:
		var lesson: Dictionary = by_id.get(pair[0], {})
		check(not lesson.is_empty() and str(lesson.quest) == pair[1] and bool(lesson.late) and int(lesson.day) == 13, "lição %s presa a %s" % [pair[0], pair[1]])
	check(bool(by_id.growth_tour.native), "quem conta o tour é a própria tela de crescimento")
	check(not by_id.has("walk_menu"), "a Rua das flores não tem lição: o menu de passeios já se explica")


## A conversa da tela de crescimento, toque a toque; o passo só conta quando ela acaba.
func _growth_talk(lesson: String, count: int, counter: String) -> void:
	await create_timer(0.6).timeout
	var page := main.find_child("GrowthPanel", true, false)
	check(page != null and str(page.get("lesson")) == lesson and bool(page.call("teaching")), "a tela de crescimento conta a conversa " + lesson)
	if page == null: return
	var talk: Control = page.get("talk")
	for n in count:
		check(_stat(counter) == 0 and int(talk.get("index")) == n, "a conversa só conta na última fala (%d)" % n)
		await create_timer(1.2).timeout
		var spot: Rect2 = talk.call("target_rect")
		if spot.has_area(): page.call("choose", str(page.get("steps")[-1].id))
		talk.call("advance")
	check(not bool(talk.call("running")), "acabou em %d falas" % count)


func _story() -> void:
	# 1. Rumo ao Aventureiro: Ir abre o crescimento; a Laís apresenta o próximo Tiro e a lista em três falas, no toque.
	check(_main() == "park_goal", "o capítulo 13 começa pelo Para crescer: " + _main())
	await create_timer(1.0).timeout
	await _pill_go()
	for wait in 240:
		await frames(1)
		if main.find_child("GrowthHeroCard", true, false) != null:
			break
	check(main.find_child("GrowthHeroCard", true, false) != null, "o Ir abriu o painel Para crescer")
	var guide: Node
	await _growth_talk("tour", 3, "growth_tour")
	await create_timer(0.5).timeout
	_quiet()
	check(_stat("growth_tour") == 1, "o tour do Para crescer contou")
	check(_progress().claimed_quests.has("park_goal") and _main() == "park_pipoca", "passo entregue sozinho; próximo: a Pipoca (%s)" % _main())

	# 2. A Pipoca: Ir leva à Praça; tocar nela é só conhecer.
	load("res://scripts/ui/frame_panel.gd").call("close_current")
	await frames(6)
	await create_timer(0.6).timeout
	# Na tela do Tiro, com a missão da Pipoca ativa, nenhuma lição aparece; na Praça a lição aponta a Pipoca.
	main.call("show_screen", &"pet")
	await create_timer(1.0).timeout
	_quiet()
	var quiet := main.find_child("WeekTutorial", true, false)
	check(quiet == null or not quiet.visible or str(quiet.get("active")) == "", "na tela do Tiro nenhuma lição está visível")
	await _pill_go("pipoca_hi")
	var pipoca_guide := await _wait_guide("pipoca_hi", 0, 80)
	await _guide_ok(pipoca_guide, "pipoca_hi aponta a Pipoca")
	for wait in 80:
		if state.call("friend_met", "pipoca"):
			break
		await create_timer(0.1).timeout
	check(state.call("friend_met", "pipoca"), "o Ir leva à Pipoca e ela é conhecida")
	await create_timer(0.5).timeout
	_quiet()
	check(_progress().claimed_quests.has("park_pipoca") and _main() == "park_duo", "a Pipoca entregou o passo; próximo: brincar junto (%s)" % _main())

	# 3. Brincar junto (a Bolinha a dois tem teste próprio): o prêmio traz os petiscos.
	var snacks := int(state.get("inventory").call("count", "carrot_snack"))
	state.call("duo_finish", "pipoca", 3, {})
	await frames(4)
	_quiet()
	check(_progress().claimed_quests.has("park_duo") and _main() == "park_treat", "a bolinha entregou sozinha; próximo: o petisco (%s)" % _main())
	check(int(state.get("inventory").call("count", "carrot_snack")) >= snacks + 2, "o prêmio da bolinha deu os petiscos")
	check(int(state.call("friend_hearts", "pipoca")) == 0, "a Pipoca ainda não tem coração")

	# 4. Um petisco para a Pipoca: Ir abre a bandeja dela; o guia aponta Dar petisco e os corações.
	await create_timer(1.0).timeout
	await _pill_go()
	guide = await _wait_guide("pipoca_treat", 1)
	await _guide_ok(guide, "petisco")
	var give := main.find_child("GiveTreat", true, false) as Button
	check(give != null and give.is_visible_in_tree() and not give.disabled, "Dar petisco na bandeja da Pipoca")
	if give == null:
		return
	check(main.find_child("Hearts", true, false) != null, "os corações aparecem na bandeja")
	var before := int(state.get("inventory").call("count", "carrot_snack"))
	give.pressed.emit()
	await create_timer(0.6).timeout
	_quiet()
	check(int(state.get("inventory").call("count", "carrot_snack")) == before - 1, "o petisco saiu da Mochila")
	check(int(state.call("friend_hearts", "pipoca")) == 1 and _stat("friend_gift:pipoca") == 1, "a Pipoca ganhou o primeiro coração")
	check(int(state.call("friends_with_hearts", 1)) == 1, "conta como o primeiro dos três amigos do Aventureiro")
	check(_progress().claimed_quests.has("park_treat") and _main() == "park_talk", "passo entregue sozinho; próximo: o Fala (%s)" % _main())

	# 5. Fala, Tiro! (o treino tem teste próprio).
	check(state.call("learn_trick", "talk") == "", "aprende o Fala: " + str(state.call("learn_trick_error", "talk")))
	await frames(4)
	_quiet()
	check(_progress().claimed_quests.has("park_talk") and _main() == "park_flowers", "o Fala entregou sozinho; próximo: a Rua das flores (%s)" % _main())

	# 6. Rua das flores: Ir abre o menu de passeios; o guia mostra o caminho novo e o nível dele, depois o Passear junto.
	await create_timer(1.0).timeout
	_rest()
	await _pill_go()
	for wait in 240:
		await frames(1)
		if main.find_child("WalkCard_flower_street", true, false) != null:
			break
	check(main.find_child("WalkCard_flower_street", true, false) != null, "o Ir abriu o menu de passeios no caminho novo")
	await create_timer(1.5).timeout
	var menu_guide := main.find_child("WeekTutorial", true, false)
	check(menu_guide == null or not menu_guide.visible or str(menu_guide.get("active")) == "", "o menu de passeios da Rua das flores não tem lição")
	var junto := main.find_child("LeashGo_flower_street", true, false) as Button
	check(junto != null, "Passear junto na Rua das flores")
	if junto == null:
		return
	_rest()
	junto.pressed.emit()
	await frames(6)
	var walk := game()
	check(walk != null and str(walk.get("route")) == "flower_street", "o passeio da Rua das flores começa")
	if walk == null:
		return
	walk.set("manual", true)
	walk.set_process(false)
	_autoplay_walk(walk)
	await frames(6)
	_quiet()
	check(_stat("route:flower_street") >= 1, "a rota contou")
	check(int(state.call("leash_level", "flower_street")) >= 1, "a Rua das flores tem o nível dela")
	check(_progress().claimed_quests.has("nina_routes") and _progress().claimed_quests.has("park_flowers"), "o passeio entregou o passo da Nina e o da história")
	check(13 in chapters, "o capítulo 13 completou")
	check(_main() == "trail_fred", "o capítulo 14 começa no Fred: " + _main())


## O passo é justamente a mãozinha no Ir da faixa.
func _points_at_go(tutorial: Node) -> bool:
	var steps: Array = tutorial.get("_shown").get("steps", [])
	var at := int(tutorial.get("step"))
	return at in range(steps.size()) and str(steps[at].get("target", "")) == "@ir"
