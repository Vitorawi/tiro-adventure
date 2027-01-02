extends SceneTree
## Tutorial da caixa do Feirante: cada passo sai do estado da caixa. Usa uma caixa de mentira com o mesmo contrato da tela
## (grupo "box_board", guide_state/tutorial_rect/guide_say/guide_hush) e toques de verdade.
## --headless --path game -s res://tests/box_lesson_test.gd

class FakeBox extends Control:
	var box := {"phase": "fill", "filled": 0}
	var spots := {}
	var said := ""
	var line: Array[String] = []

	func _ready() -> void:
		add_to_group(&"box_board")
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		z_index = 7

	func guide_state() -> Dictionary: return box
	func tutorial_rect(id: String) -> Rect2: return spots.get(id, Rect2())
	var pointed := ""
	func guide_point(id: String) -> void: pointed = id
	func guide_hush() -> void: said = ""
	func guide_say(text: String) -> void:
		if text != said: line.append(text)
		said = text

var failures := 0
var state: Node
var main: Control
var guide: Node
var fake: FakeBox


func _initialize() -> void:
	_run.call_deferred()
	create_timer(100).timeout.connect(func() -> void: quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("BOX LESSON: " + message)


func wait(seconds: float = 0.25) -> void:
	await create_timer(seconds).timeout


func tap(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		root.push_input(click)
	await wait()


## Toque de quem já leu.
func next(at: Vector2) -> void:
	await wait(0.5)
	await tap(at)


## A fala `at` da lição `cart`, já com os nomes da caixa.
func said(at: int) -> String:
	for lesson: Dictionary in root.get_node("Database").week_tutorials:
		if lesson.id == "cart": return load("res://scripts/ui/box_guide.gd").call("fill", str(lesson.steps[at].say))
	return ""


func says(text: String, why: String) -> void:
	check(fake.said == text, "%s: esperava \"%s\", veio \"%s\" (lição %s, passo %s)" % [why, text, fake.said, guide.get("active"), guide.get("step")])


func put(change: Dictionary) -> void:
	fake.box.merge(change, true)
	await wait()


func _stat(id: String, value: int) -> void:
	state.get("progress").stats[id] = value


func _only(ids: Array, quests_before: String) -> void:
	for lesson: Dictionary in root.get_node("Database").week_tutorials:
		if lesson.id in ids:
			state.get("week").tutorial.erase(lesson.id)
		else:
			state.get("week").tutorial[lesson.id] = {"done": true}
	state.get("progress").claimed_quests.clear()
	var quests: Dictionary = root.get_node("Database").quests
	var aim: Dictionary = quests[quests_before]
	for id: String in quests:
		if quests[id].get("kind") == "main" and int(quests[id].chapter) * 1000 + int(quests[id].order) < int(aim.chapter) * 1000 + int(aim.order):
			state.get("progress").claimed_quests[id] = true


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	load("res://scripts/ui/home_pace.gd").set("enabled", false)
	root.size = Vector2i(360, 780)
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.get("week").tutorial["arrival"] = {"done": true}
	_only(["cart", "box_tip", "box_gift", "box_known", "box_level", "box_more", "box_help", "box_buy", "box_one", "box_ring"], "week_cart_order")
	state.get("progress").stats["talk:merchant"] = 1
	state.get("progress").seen["npc_intro:merchant"] = true
	state.call("dev_grant_upgrade", "stove")
	state.call("_mark_all_seen")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await wait(0.5)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	guide = main.find_child("WeekTutorial", true, false)
	guide.set("_resume_pending", false)
	fake = FakeBox.new()
	fake.spots = {"@box_demo_goal": Rect2(30, 220, 300, 90), "@box_demo_two": Rect2(30, 220, 300, 90), "@box_demo_follow": Rect2(30, 220, 300, 90), "@box_demo_cook": Rect2(30, 220, 300, 90), "@box_demo_close": Rect2(30, 220, 300, 90),
		"@box_demo_old": Rect2(30, 220, 300, 90), "@box_demo_tip": Rect2(30, 220, 300, 90),
		"@box_slots": Rect2(30, 220, 300, 90), "@box_slot": Rect2(30, 220, 90, 90), "@box_tray": Rect2(20, 340, 320, 60),
		"@box_stars": Rect2(120, 170, 120, 30), "@box_ready": Rect2(40, 460, 80, 80), "@box_invent": Rect2(230, 460, 90, 80)}
	main.add_child(fake)
	await wait()

	# 1. A primeira caixa, seguindo tudo.
	var blank := Vector2(180, 620)
	await wait(0.6)
	check(fake.said == "Faça o máximo de pratos só com isto!", "abriu dizendo o objetivo: " + fake.said)
	check(fake.pointed == "@box_demo_goal", "e a mão passa pela bandeja e põe os pratos")
	await tap(blank)
	says(said(15), "um toque em qualquer lugar passa a fala")
	check(fake.pointed == "@box_demo_cook", "a mão cozinha")
	await tap(blank)
	says(said(15), "toque em cima da hora não pula a fala")
	await wait(5.5)
	says(said(15), "parada, a fala espera: nada passa sozinho")
	check((main.find_child("BoxTapHint", true, false) as Control).visible, "a pílula diz que é só tocar")
	check(not (main.find_child("WeekTutorialHint", true, false) as Control).visible, "nada de balão solto: quem fala é o Feirante")
	await next(blank)
	says(said(16), "terceira fala")
	check(fake.pointed == "@box_demo_close", "a mão fecha a caixa")
	await next(blank)
	says("Só 2? Pode mandar, mas vale 4.", "dois pratos também vão")
	await next(blank)
	says("Puxe o prato até o lugar dele.", "acabou de explicar: o gesto")
	check(not (main.find_child("BoxTapHint", true, false) as Control).visible, "no gesto a pílula some")
	await wait(0.8)
	check((guide.get("_hand") as Control).is_visible_in_tree(), "a mãozinha mostra o arrasto")
	await put({"filled": 1})
	says("Agora este! Puxe para o lugar dele.", "ainda há prato pronto que cabe")
	fake.spots["@box_ready"] = Rect2()
	await wait()
	says("Falta outro tipo. Vamos inventar?", "sem prato pronto: Inventar")
	await put({"filled": 2})
	says("Falta outro tipo. Vamos inventar?", "dois pratos")
	await put({"filled": 1})
	says("Falta outro tipo. Vamos inventar?", "tirou um: a fala já ouvida não volta")
	await put({"stuck": true})
	check(fake.said == "Falta outro tipo. Vamos inventar?", "sem o botão da dica à vista, nada muda")
	fake.spots["@box_tip"] = Rect2(20, 560, 80, 44)
	await wait()
	says("Assim não fecha. Peça uma dica!", "travou: a dica passa na frente")
	_stat("box_tip", 1)
	await put({"stuck": false, "known": true})
	says("Este já foi em outra caixa: tira 2.", "prato repetido")
	await next(blank)
	fake.spots["@box_close"] = Rect2(80, 560, 200, 60)
	await put({"phase": "full", "filled": 3})
	says("Os três no lugar! Feche a caixa.", "cheia")

	# 2. Fechou: presente, nível e Comprar, uma vez cada.
	_stat("box_closed", 1)
	state.get("progress").claimed_quests["week_cart_order"] = true
	fake.spots["@box_gift"] = Rect2(120, 260, 120, 120)
	await put({"phase": "gift"})
	says("Caixa de 6! Toque no presente.", "presente")
	_stat("box_gift", 1)
	fake.spots["@box_level"] = Rect2(60, 120, 240, 30)
	await put({"phase": "result"})
	says("As estrelas enchem a barra do nível!", "resultado")
	await next(blank)
	fake.spots["@box_buy"] = Rect2(140, 690, 80, 60)
	await put({"phase": "fill", "filled": 0, "known": false})
	says("Prato repetido tira 2 estrelas.", "segunda caixa: como guardar as 6")
	for i in 3:
		await next(blank)
	says("", "Comprar espera a terceira caixa")
	_stat("box_closed", 2)
	await wait()
	says("Aqui eu também vendo!", "terceira caixa: Comprar")
	await next(blank)
	says("", "depois disso ele deixa jogar")
	check(guide.get("visible") == false, "sem mãozinha sobrando")
	await put({"one": true})
	says("Aqui cada um só entra uma vez!", "um de cada")
	await next(blank)

	# O "?" conta tudo de novo, quantas vezes a pessoa quiser.
	for turn in 2:
		state.get("week").tutorial["box_help"] = {"asked": true}
		await wait()
		check(fake.said.begins_with("Faça o máximo "), "o ? recomeça do zero")
		for i in 7:
			await next(blank)
		says("", "e termina")

	# 3. Capítulo 11: o mordedor.
	_only(["box_ring"], "teeth_3_ring")
	await wait()
	says("No nível 4 eu trago o mordedor!", "mordedor")

	# 4. Quem vai na frente não ouve o que já fez; a oferta da dica só vem para quem parou.
	_only(["cart"], "week_cart_order")
	_stat("box_closed", 0)
	fake.spots["@box_ready"] = Rect2(40, 460, 80, 80)
	fake.line.clear()
	await put({"filled": 2, "one": false})
	says("Agora este! Puxe para o lugar dele.", "pulou as falas do começo")
	check(said(15) not in fake.line, "nenhuma fala atrasada")
	var rule := {"phase": "fill", "after": true, "still": 20}
	check(not load("res://scripts/ui/box_guide.gd").call("holds", rule, {"phase": "fill", "after": true}, 5.0) and load("res://scripts/ui/box_guide.gd").call("holds", rule, {"phase": "fill", "after": true}, 21.0)
		and not load("res://scripts/ui/box_guide.gd").call("holds", rule, {"phase": "fill", "after": false}, 60.0), "dica oferecida só depois de 20 s parado e da 2ª caixa em diante")
	print("BOX LESSON TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)
