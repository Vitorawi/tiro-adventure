extends SceneTree
## Capturas do que o capítulo 12 ganhou: cada parada do tour da Praça, a régua de coragem e a carta da foto do primeiro
## passeio. NÃO é teste: roda SEM --headless, com --resolution 360x780 (ou 390x844, 412x915), e grava em
## build/screenshots/praca_ch12/. Falha (código 1) se o balão ou o alvo do guia saírem da tela, se o balão cobrir o alvo
## ou se o alvo apontado for invisível.
##   godot --path game --resolution 360x780 -s res://tests/praca_ch12_shots.gd

const T0 := 1791957600.0
const DT := 1.0 / 30.0
const ORDER := ["park_leash", "park_training", "park_tour", "park_meet_nina", "park_first_walk", "park_courage", "park_photo"]

var failures := 0
var state: Node
var db: Node
var main: Control
var leash: GDScript
var places: GDScript
var chapters: Array[int] = []


var out := "praca_ch12"


func shot(name: String, wait: float = 0.3) -> void:
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://").path_join("../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(dir)
	var image := root.get_texture().get_image()
	image.save_png(dir.path_join("%s_%dx%d.png" % [name, image.get_width(), image.get_height()]))


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(420.0).timeout.connect(func() -> void:
		push_error("PRACA CH12 SHOTS: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("PRACA CH12 SHOTS: " + message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func _progress() -> RefCounted:
	return state.get("progress")


func _main() -> String:
	return str(_progress().call("current_main_quest"))


func _quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])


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
func _wait_guide(id: String, n: int, tries: int = 60) -> Node:
	var guide := main.find_child("WeekTutorial", true, false)
	for i in tries:
		if guide != null and guide.visible and str(guide.get("active")) == id and int(guide.get("step")) == n:
			await create_timer(0.3).timeout  # a mão e o balão assentam
			return guide
		await create_timer(0.1).timeout
	check(false, "o guia não chegou em %s passo %d (ativo: %s %s)" % [id, n, str(guide.get("active")) if guide != null else "?", str(guide.get("step")) if guide != null else "?"])
	return null


## O guia está de pé e o alvo e o balão cabem na tela.
func _guide_ok(guide: Node, label: String) -> void:
	if guide == null:
		return
	var view := root.get_visible_rect()
	var anchor: Rect2 = guide.get("_anchor_rect")
	check(anchor.has_area() and view.encloses(anchor.grow(-1.0)), "%s: alvo visível dentro da tela (%s)" % [label, anchor])
	var bubble := guide.get("_balloon") as Control
	if bubble == null or not bubble.visible:
		bubble = guide.get("_hint") as Control
	check(bubble != null and bubble.visible and view.encloses(bubble.get_global_rect().grow(-1.0)), "%s: balão dentro da tela (%s)" % [label, bubble.get_global_rect() if bubble != null else "?"])
	check(bubble == null or not bubble.get_global_rect().intersects(anchor.grow(-6.0)), "%s: o balão não cobre o alvo" % label)


func _accept(guide: Node) -> void:
	var accept := guide.find_child("TutorialAccept", true, false) as Button
	check(accept != null and accept.is_visible_in_tree(), "Entendi visível")
	if accept != null:
		accept.pressed.emit()


## Aperta a pílula do passo e o "Ir" do cartão, como a pessoa.
func _pill_go(lesson: String = "") -> void:
	main.call("show_screen", &"pet")  # a pílula do passo só aparece na aba do Tiro
	await create_timer(0.6).timeout
	_quiet()
	if lesson != "":
		var hand := await _wait_guide(lesson, 0)
		_guide_ok(hand, "pílula (%s)" % lesson)
		await shot("b0_pilula_" + lesson)
	var button := main.find_child("NextStep", true, false) as Button
	check(button != null and button.is_visible_in_tree(), "a pílula do passo está na tela (%s)" % [str(main.find_child("NextStep", true, false))])
	if button == null:
		return
	button.pressed.emit()
	await create_timer(0.5).timeout
	var go := main.find_child("StepCardGo", true, false) as Button
	check(go != null, "o cartão do passo tem Ir")
	if go != null:
		go.pressed.emit()
	await create_timer(0.8).timeout


func _tap(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = point
	down.global_position = point
	root.push_input(down)
	await frames(2)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = point
	up.global_position = point
	root.push_input(up)
	await frames(2)


func _autoplay_training(walk: Control) -> void:
	var bot: GDScript = load("res://tests/helpers/leash_bot.gd")
	var done := {}
	var guard := 0
	while is_instance_valid(walk) and guard < 12000 and str(walk.get("state")) != "training_done":
		guard += 1
		var wait := str(walk.get("_tut_wait"))
		if str(walk.get("state")) == "tutorial":
			if wait == "duck":
				walk.call("duck_press")
			else:
				walk.call("jump_press")
		elif str(walk.get("state")) == "walk":
			bot.call("apply_due", walk, float(walk.get("_clock")), done, [])
		step(walk)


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
	state.set("test_time", T0)
	state.set("unlimited_storage", false)
	root.get_node("Events").connect("chapter_completed", func(index: int) -> void: chapters.append(index))
	await frames(2)
	_data()
	state.call("dev_start_teething")
	check(state.call("grow") == "", "cresce para Dentinhos")
	check(state.call("claim_quest", "growth_3_teething") == "", "prêmio do crescimento")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(4)
	_quiet()
	await _story()
	print("PRACA CH12 SHOTS TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


## Os sete passos do capítulo 12, na ordem, e as lições presas à missão certa.
func _data() -> void:
	var quests: Dictionary = db.get("quests")
	var ids: Array = []
	for id: String in _progress().call("main_quests", 12):
		ids.append(id)
	check(ids == ORDER, "capítulo 12 na ordem: %s" % [ids])
	check(str(quests.park_tour.npc) == "lais" and str(quests.park_courage.npc) == "nina" and str(quests.park_photo.npc) == "lais", "quem fala em cada passo novo")
	check(str(quests.park_tour.goals[0].key) == "park_tour" and str(quests.park_courage.goals[0].key) == "courage_tour" and str(quests.park_photo.goals[0].key) == "photo_open:h_first_walk", "objetivos novos por contador")
	check(quests.nina_meet.requirements.quests == ["park_tour"], "a Nina só começa depois do passeio pela Praça")
	for id: String in ["park_tour", "park_courage", "park_photo"]:
		check(bool(quests[id].get("auto_claim", false)) and int(quests[id].rewards.coins) in range(10, 21), "%s: entrega sozinho, prêmio pequeno" % id)
	var by_id := {}
	for lesson: Dictionary in db.get("week_tutorials"):
		by_id[str(lesson.id)] = lesson
	for pair: Array in [["park_tour", "park_tour"], ["courage_go", "park_courage"], ["courage_strip", "park_courage"], ["photo_first_walk", "park_photo"]]:
		var lesson: Dictionary = by_id.get(pair[0], {})
		check(not lesson.is_empty() and str(lesson.quest) == pair[1] and bool(lesson.late) and int(lesson.day) == 12, "lição %s presa a %s" % [pair[0], pair[1]])
	var menu: Dictionary = by_id.walk_menu
	check(menu.steps.size() == 1 and str(menu.steps[0].target) == "LeashGo_flower_street", "walk_menu não repete mais a coragem")
	check(str(by_id.park_tour.steps[0].target) == "@place_walk" and str(by_id.park_tour.steps[1].target) == "@place_trail", "o tour aponta o portão e a trilha")


func _story() -> void:
	# 1. Coleira e ida a pé até a Praça.
	check(_main() == "park_leash", "começa pela coleira: " + _main())
	main.call("show_screen", &"bag")
	root.get_node("Events").sheet_requested.emit("Coleira", load("res://scripts/ui/sheet_builder.gd").call("item_detail", "first_leash"))
	await frames(6)
	var give := main.find_child("GiveGrowth_first_leash", true, false) as Button
	check(give != null, "Dar a coleira")
	if give == null:
		return
	give.pressed.emit()
	var celebration := main.get("_celebration") as CanvasLayer
	var waited := 0
	while not celebration.visible and waited < 40:
		waited += 1
		await create_timer(0.1).timeout
	var go := celebration.find_child("Primary", true, false) as Button
	check(go != null, "convite da coleira")
	if go == null:
		return
	_rest()
	go.pressed.emit()
	await frames(8)
	var walk := game()
	check(walk != null and bool(walk.get("_training")) and bool(walk.get("_arrival")), "a ida começa")
	if walk == null:
		return
	walk.set("manual", true)
	walk.set_process(false)
	_autoplay_training(walk)
	var arrive := walk.get("_tut_button") as Button
	check(arrive != null and arrive.text == "Entrar na Praça", "Entrar na Praça")
	arrive.pressed.emit()
	await frames(30)
	_quiet()
	check(_progress().claimed_quests.has("park_training") and _main() == "park_tour", "chegou à Praça; próximo passo: Conhecer a Praça (%s)" % _main())
	check(not bool(_progress().call("npc_visible", "nina")), "a Nina ainda não está na Praça")
	check(int(_progress().call("stat", "park_tour")) == 0, "o tour ainda não contou")

	# 2. Conhecer a Praça: o guia aponta o portão e a trilha, cada um com Entendi.
	var guide := await _wait_guide("park_tour", 0)
	_guide_ok(guide, "tour portão")
	await shot("a1_tour_portao")
	if guide == null:
		return
	check(_main() == "park_tour", "o passo só termina no Entendi final")
	_accept(guide)
	guide = await _wait_guide("park_tour", 1)
	_guide_ok(guide, "tour trilha")
	await shot("a2_tour_trilha")
	if guide == null:
		return
	check(int(_progress().call("stat", "park_tour")) == 0, "ainda falta a trilha")
	_accept(guide)
	await create_timer(0.5).timeout
	_quiet()
	check(int(_progress().call("stat", "park_tour")) == 1, "o tour contou ao fim")
	check(_progress().claimed_quests.has("park_tour") and _main() == "park_meet_nina", "passo entregue sozinho; próximo: a Nina (%s)" % _main())
	check(bool(_progress().call("npc_visible", "nina")), "a Nina aparece depois do tour")

	# 3. A Nina e o painel de passeios (guia dos dois botões); o primeiro passeio junto.
	places.call("open_npc", "nina")
	await frames(4)
	check(_main() == "park_first_walk", "falar com a Nina abre o primeiro passeio: " + _main())
	main.find_child("IntroductionNext", true, false).emit_signal("pressed")
	await frames(3)
	_rest()
	(main.find_child("IntroductionGo", true, false) as Button).pressed.emit()
	for wait in 240:
		await frames(1)
		if main.find_child("LeashGo_park_loop", true, false) != null:
			break
	guide = await _wait_guide("walk_choice", 0)
	for n in 2:
		if guide == null:
			break
		_accept(guide)
		guide = await _wait_guide("walk_choice", n + 1)
	var junto := main.find_child("LeashGo_park_loop", true, false) as Button
	check(junto != null, "Passear junto no painel")
	if junto == null:
		return
	junto.pressed.emit()
	await frames(6)
	var first := game()
	check(first != null and str(first.get("route")) == "park_loop", "o passeio começa")
	if first == null:
		return
	first.set("manual", true)
	first.set_process(false)
	_autoplay_walk(first)
	await frames(6)
	_quiet()
	check(_progress().claimed_quests.has("park_first_walk"), "o passeio entregou o passo da Nina")
	check(_main() == "park_courage", "próximo passo: a coragem do Tiro (%s)" % _main())
	check(int(state.call("photo_sealed", "h_first_walk")) == 1, "a foto do primeiro passeio chegou fechada")
	check(12 not in chapters, "o capítulo 12 ainda não acabou")

	# 4. A coragem do Tiro: Ir leva ao painel de passeios, onde o guia explica a régua em três Entendi.
	await create_timer(1.5).timeout
	await _pill_go("courage_go")
	for wait in 240:
		await frames(1)
		if main.find_child("CourageStrip", true, false) != null:
			break
	check(main.find_child("CourageStrip", true, false) != null, "o Ir abriu o painel de passeios com a régua")
	for n in 3:
		guide = await _wait_guide("courage_strip", n)
		_guide_ok(guide, "coragem %d" % n)
		await shot("b%d_coragem_passo%d" % [n + 1, n + 1])
		if guide == null:
			return
		check(int(_progress().call("stat", "courage_tour")) == 0, "a coragem só conta no último Entendi (passo %d)" % n)
		_accept(guide)
	await create_timer(0.5).timeout
	_quiet()
	check(int(_progress().call("stat", "courage_tour")) == 1, "a lição da régua contou")
	check(_progress().claimed_quests.has("park_courage") and _main() == "park_photo", "passo entregue; próximo: a foto (%s)" % _main())

	# 5. A foto: Ir abre o Álbum; a mão aponta a carta fechada; Abrir conta o passo e fecha o capítulo.
	root.get_node("Events").sheet_close_requested.emit()
	await frames(6)
	await create_timer(1.0).timeout
	main.call("show_screen", &"pet")
	await create_timer(0.6).timeout
	_quiet()
	guide = await _wait_guide("photo_first_walk", 1)
	_guide_ok(guide, "foto: botão do Álbum")
	await shot("c1_foto_botao_album")
	var album_button := main.find_child("AlbumButton", true, false) as Button
	check(album_button != null and album_button.is_visible_in_tree(), "botão do Álbum na tela do Tiro")
	if album_button == null:
		return
	album_button.pressed.emit()
	for wait in 80:
		await create_timer(0.1).timeout
		if main.find_child("AlbumCard_h_first_walk", true, false) != null:
			break
	var card := main.find_child("AlbumCard_h_first_walk", true, false) as Control
	check(card != null, "a foto do passeio está no Álbum")
	guide = await _wait_guide("photo_first_walk", 2)
	_guide_ok(guide, "foto")
	await shot("c2_foto_carta_fechada")
	if card == null:
		return
	check(int(_progress().call("stat", "photo_open:h_first_walk")) == 0, "a foto ainda está fechada")
	await _tap(card)
	var viewer: Control = load("res://scripts/ui/card_viewer.gd").get("current")
	for wait in 20:
		if viewer != null:
			break
		await create_timer(0.1).timeout
		viewer = load("res://scripts/ui/card_viewer.gd").get("current")
	check(viewer != null and str(viewer.get("photo_id")) == "h_first_walk", "tocar na carta abre a revelação")
	await shot("c3_foto_revelacao", 0.8)
	check(int(state.call("photo_sealed", "h_first_walk")) == 1, "a carta só abre no botão Abrir")
	var open := viewer.find_child("OpenCard", true, false) as Button if viewer != null else null
	check(open != null, "botão Abrir na carta")
	if open == null:
		return
	open.pressed.emit()
	await frames(6)
	await create_timer(0.5).timeout
	check(int(_progress().call("stat", "photo_open:h_first_walk")) == 1 and int(state.call("photo_sealed", "h_first_walk")) == 0, "a carta abriu e contou")
	_quiet()
	check(_progress().claimed_quests.has("park_photo"), "passo da foto entregue")
	await shot("c4_foto_aberta", 0.8)
	check(12 in chapters, "o capítulo 12 completou")
	check(_main() == "park_pipoca", "o capítulo 13 começa na Pipoca: " + _main())
