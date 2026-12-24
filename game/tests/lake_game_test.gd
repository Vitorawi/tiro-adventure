extends SceneTree
## Tela da lagoa (pesca v2) com toque de verdade (`push_input`): abrir pelo mapa, lançar, atrair, fisgar, brigar,
## recolher, cartão, pescar mais, sair no meio, a primeira pesca com a vovó, sem isca e geladeira cheia.
## --headless --path game -s res://tests/lake_game_test.gd

const BOT := "res://tests/helpers/lake_bot.gd"

var failures := 0
var state: Node
var main: Control
var farm: Control
var game: Control
var bot: GDScript
var phases := {}
var _down := false
var _at := Vector2(180.0, 600.0)


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("LAGOA: " + message)


func _frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func _lake() -> Control:
	return (load("res://scripts/ui/lake_game.gd") as GDScript).get("current") as Control


func _running() -> bool:
	return bool((load("res://scripts/ui/lake_game.gd") as GDScript).call("running"))


func _fishing() -> RefCounted:
	return state.get("fishing")


func _count(item: String) -> int:
	return int((state.get("inventory") as RefCounted).call("count", item))


func _run_of() -> RefCounted:
	return game.get("run")


func _now() -> String:
	return str(_run_of().get("state"))


func _fish_total() -> int:
	var total := 0
	var fish: Dictionary = root.get_node("Database").fishing.fish
	for id: String in fish:
		total += _count(id)
	return total


# --- Toque de verdade ---------------------------------------------------------------------------------------------

func _press(at: Vector2) -> void:
	_at = at
	_down = true
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.pressed = true
	event.position = at
	root.push_input(event, true)


func _lift() -> void:
	if not _down:
		return
	_down = false
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.pressed = false
	event.position = _at
	root.push_input(event, true)


func _drag(dx: float, dy: float = 0.0) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 0
	_at += Vector2(dx, dy)
	event.position = _at
	event.relative = Vector2(dx, dy)
	root.push_input(event, true)


func _tap(at: Vector2) -> void:
	_press(at)
	_lift()


func _click(name_text: String) -> bool:
	var button := game.find_child(name_text, true, false) as BaseButton
	if button == null:
		check(false, "botão ausente: " + name_text)
		return false
	button.pressed.emit()
	return true


# --- Passos ---------------------------------------------------------------------------------------------------------

func _open() -> void:
	if _running():
		_lake().call("cancel")
	await _frames()
	_down = false
	phases.clear()
	farm.call("open_fishing")
	await _frames()
	game = _lake()
	check(game != null and _running(), "tocar na lagoa abre a tela")
	if game == null:
		return
	# Relógio na mão do teste.
	game.set("manual", true)
	game.set_process(false)
	game.call("advance", 0.1)


func _advance(seconds: float = 1.0 / 60.0) -> void:
	game.call("advance", seconds)
	var guide: Node = game.get("guide")
	if bool(guide.get("active")) and str(guide.get("phase")) != "":
		phases[str(guide.get("phase"))] = true


func _cast() -> void:
	_press(Vector2(180, 560))
	_advance(0.2)
	_drag(30.0)
	_advance(0.2)
	_lift()
	check(_now() == "cast", "arrastar e soltar lança (%s)" % _now())


## Atrai com o robô até a mordida; a fisgada é um toque de verdade.
func _attract_and_hook() -> bool:
	for attempt in 3:
		var brain: RefCounted = bot.get("Brain").new("good", bot.get("SKILLS"), 11 + attempt)
		for i in 60 * 60:
			var now := _now()
			if now == "bite":
				if bool(_run_of().get("holding")):
					_run_of().call("release")  # o dedo do robô sai antes do toque de verdade
				for j in 12:
					_advance()
				_tap(Vector2(180, 600))
				_advance()
				if _now() == "fight":
					_wait_banner()
					return true
				break
			if now in ["lure", "nibble"]:
				brain.call("think", _run_of())
			elif now == "aim":
				_cast()
			_advance()
	check(false, "a mordida não veio (%s)" % _now())
	return false


## A apresentação do peixe passa sozinha (ou num toque).
func _wait_banner() -> void:
	var guide: Node = game.get("guide")
	for i in 240:
		if (guide.get("_banner") as Dictionary).is_empty():
			return
		_advance()


## Marca como já vistas a parte do personagem e as dicas de golpe (os testes que não são da aula).
func _seen_tips() -> void:
	var keys: Array[String] = ["lake_tip:personality", "ui:lake_control_2"]
	for key: String in (load("res://scripts/ui/lake_tutorial.gd") as GDScript).get_script_constant_map().TIPS:
		keys.append("lake_tip:" + key)
	state.call("mark_seen", keys)


## Briga e rede só com o dedo: segura, puxa para o lado contrário, solta no salto e no mergulho.
func _fight(until_state: String = "") -> void:
	for i in 60 * 120:
		var run := _run_of()
		var now := _now()
		if now == until_state or str(game.get("phase")) != "play":
			break
		if now == "fight":
			var fight: RefCounted = run.get("fight")
			var warning := float(fight.get("warn_left")) > 0.0
			var mood := str(fight.get("warn_kind")) if warning else str(fight.get("mood"))
			var side := int(fight.get("warn_dir")) if warning else int(fight.get("run_dir"))
			if mood in ["dive", "jump", "shock"] or float(run.get("line").get("heat")) > 0.8:
				_lift()
			else:
				if not _down:
					_press(Vector2(180, 620))
				if mood == "stuck":
					_drag(60.0 if (i / 8) % 2 == 0 else -60.0)
				elif side != 0 and float(fight.get("lean")) * side > -0.8:
					_drag(-side * 16.0)
		elif now == "net":
			if bool(run.call("in_net")):
				_lift()
				_tap(Vector2(180, 620))
		_advance()


func _land() -> void:
	for i in 600:
		if str(game.get("phase")) != "landed":
			return
		_advance()


func _restored() -> void:
	await _frames()
	check(not _running(), "a lagoa fechou")
	check((main.get("_hud") as Control).visible, "o HUD voltou")
	check(not bool(main.call("tabs_hidden")), "as abas voltaram")
	check((main.get_node("Layout/Screens") as Control).visible, "a tela de trás voltou")
	check(not bool(main.call("minigame_running")), "a casca sabe que acabou")


func _reset(baits: int = 10) -> void:
	if _running():
		_lake().call("cancel")
	await _frames()
	state.call("cancel_lake")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("_mark_all_seen")
	state.call("finish_fishing_tutorial")
	_seen_tips()
	state.call("dev_week_goto", 3)
	state.call("dev_week_hour", 14)
	state.call("dev_content_day", 6)
	state.call("dev_give_rod", "bamboo_rod")
	var inventory: RefCounted = state.get("inventory")
	inventory.call("from_dict", {})
	if baits > 0:
		inventory.call("add", "bait_worm", baits)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	bot = load(BOT)
	Motion.reduced = true
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(4)
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await _frames(4)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	farm = main.find_child("World_farm", true, false)

	# `-- --only=golden_rest,no_bait` roda só esses passos.
	var only: PackedStringArray = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	for step: String in ["catch_and_exit", "bench", "almanac", "tutorial", "veteran", "replay", "tips", "tips_screen", "no_bait", "golden_rest", "trial", "hops", "changed", "full_fridge"]:
		if only.is_empty() or step in only:
			await call("_test_" + step)

	if _running():
		_lake().call("cancel")
	await _frames()
	print("LAKE_GAME_TEST: %s" % ("PASS" if failures == 0 else "%d FALHAS" % failures))
	quit(1 if failures else 0)


func _test_catch_and_exit() -> void:
	await _reset()
	await _open()
	check(not (main.get("_hud") as Control).visible, "o HUD some na lagoa")
	check(bool(main.call("tabs_hidden")), "as abas somem na lagoa")
	# Um segundo dedo não faz nada.
	_press(Vector2(180, 560))
	var other := InputEventScreenTouch.new()
	other.index = 1
	other.pressed = true
	other.position = Vector2(40, 400)
	root.push_input(other, true)
	_advance(0.1)
	check(int(game.get("_finger")) == 0, "só o primeiro dedo vale")
	_lift()
	_advance(0.1)
	var baits := _count("bait_worm")
	var before := _fish_total()
	if not await _attract_and_hook():
		return
	check(_count("bait_worm") == baits - 1, "a fisgada gasta a isca")
	_fight()
	_land()
	if str(game.get("phase")) != "card":
		check(false, "o peixe devia estar na rede (%s / %s)" % [str(game.get("phase")), _now()])
		return
	var out: Dictionary = game.get("outcome")
	check(bool(out.caught), "pegou")
	check(_fish_total() == before + int(out.qty), "o peixe entra uma vez só")
	for node_name: String in ["ResultFish", "ResultName", "ResultCm", "ResultPaws", "ResultAgain"]:
		check(game.find_child(node_name, true, false) != null, "cartão sem " + node_name)
	_advance(1.0)
	check(_fish_total() == before + int(out.qty), "o cartão aberto não entrega de novo")
	await _tap_exit_on_card()
	_click("ResultAgain")
	await _frames()
	_advance(0.2)
	check(str(game.get("phase")) == "play" and _now() == "aim", "Pescar mais volta à mira")
	# Sair no meio da briga pergunta; fora dela sai na hora.
	_cast()
	if not await _attract_and_hook():
		return
	baits = _count("bait_worm")
	_click("LakeExit")
	_advance(0.1)
	check(game.find_child("LakeConfirm", true, false) != null, "sair na briga pergunta")
	_click("ConfirmKeep")
	await _frames()
	check(_running() and not bool(game.get("confirming")), "Continuar segue a briga")
	_click("LakeExit")
	_advance(0.1)
	_click("ConfirmEnd")
	await _restored()
	check(_count("bait_worm") == baits + 1, "desistir devolve a isca (%d)" % _count("bait_worm"))
	check((_fishing().get("cast") as Dictionary).is_empty(), "sem pesca pendurada")
	await _open()
	_click("LakeExit")
	await _restored()


## O X com o cartão aberto está por cima: o toque dele cai no X (e não no cartão).
func _tap_exit_on_card() -> void:
	var exit := game.get("exit_button") as Button
	var hit := {"n": 0}
	var mark := func() -> void: hit.n += 1
	var others := exit.pressed.get_connections()
	for row: Dictionary in others:
		exit.pressed.disconnect(row.callable)
	exit.pressed.connect(mark)
	_click_at(exit.get_global_rect().get_center())
	await _frames()
	check(hit.n == 1, "o X recebe o toque com o cartão aberto")
	exit.pressed.disconnect(mark)
	for row: Dictionary in others:
		exit.pressed.connect(row.callable)


## Toque de mouse (os botões usam a interface; o toque do celular vira mouse).
func _click_at(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		root.push_input(event, true)


## O livro aberto de dentro da lagoa: a pescaria para, e fechando volta de onde estava.
func _test_almanac() -> void:
	await _reset()
	await _open()
	_advance(0.2)
	var almanac := load("res://scripts/ui/fish_almanac.gd") as GDScript
	_click("LakeBook")
	await _frames(4)
	var book := almanac.call("current") as CanvasLayer
	check(book != null and book.visible and bool(game.call("almanac_open")), "o Almanaque abre por cima da lagoa")
	var stopped := float(_run_of().get("time"))
	_advance(1.0)
	_press(Vector2(180, 560))
	_advance(0.2)
	_lift()
	check(is_equal_approx(float(_run_of().get("time")), stopped) and _now() == "aim", "com o livro aberto a lagoa fica parada")
	almanac.call("close")
	await _frames(4)
	check(almanac.call("current") == null and _running(), "fechar o livro volta à lagoa")
	check(not (main.get("_hud") as Control).visible and bool(main.call("tabs_hidden")), "o HUD e as abas seguem escondidos")
	_advance(0.3)
	check(float(_run_of().get("time")) > stopped, "a lagoa volta a andar")
	_cast()
	_click("LakeExit")
	await _frames()
	if _running():
		_click("ConfirmEnd")
	await _restored()


## A aula inteira só com o dedo: faz o que cada balão pede; os passos congelam até lá.
func _lesson(until_done: bool = true) -> void:
	var guide: Node = game.get("guide")
	for i in 60 * 120:
		if until_done and not bool(guide.get("active")):
			return
		var step := str(guide.get("phase"))
		var now := _now()
		if bool(guide.call("_tap_step")):
			_lift()
			_advance(0.3)
			_tap(Vector2(14, 420))
		else:
			match step:
				"aim":
					_cast()
				"drag", "hops":
					if not _down:
						_press(Vector2(180, 560))
					var up := -1.0 if (i / 20) % 2 == 0 else 1.0
					_drag((3.0 if (i / 60) % 2 == 0 else -3.0) if step == "drag" else 0.0, up * 1.6)
				"haul", "reel":
					if not _down:
						_press(Vector2(180, 620))
				"heat":
					_lift()
				"bite":
					_lift()
					_tap(Vector2(180, 620))
				"pull":
					if not _down:
						_press(Vector2(180, 620))
					var run := _run_of()
					var side := int(guide.call("_side", run))
					if side != 0 and float((run.get("fight") as RefCounted).get("lean")) * side > -0.9:
						_drag(-side * 16.0)
				"net":
					if bool(_run_of().call("in_net")):
						_lift()
						_tap(Vector2(180, 620))
				_:
					if now == "fight":
						var fight: RefCounted = _run_of().get("fight")
						if str(fight.get("mood")) in ["dive", "jump", "shock"] or float((_run_of().get("line") as RefCounted).get("heat")) > 0.8:
							_lift()
						elif not _down:
							_press(Vector2(180, 620))
					else:
						_lift()
		_advance()


func _test_tutorial() -> void:
	await _reset()
	_fishing().set("tutorial", {"step": 0, "done": false})
	(state.get("progress").seen as Dictionary).erase("lake_tip:personality")
	await _open()
	_advance(0.3)
	var guide: Node = game.get("guide")
	check(game.find_child("GuideBalloon", true, false) != null and str(guide.get("phase")) == "rod", "a aula começa nos três botões")
	var time := float(_run_of().get("time"))
	_tap(Vector2(14, 420))
	_advance(0.3)
	check(str(guide.get("phase")) == "bait" and game.find_child("TackleBox", true, false) == null, "um toque passa o passo")
	var baits := _count("bait_worm")
	_lesson()
	for step: String in ["aim", "drag", "hops", "ring", "bite", "haul", "heat", "knots", "reel", "net", "nature", "book", "page", "trio"]:
		check(phases.has(step), "tutorial sem o passo " + step)
	check(bool(state.call("fishing_tutorial_done")), "tutorial concluído")
	check(_count("bait_worm") == baits, "a primeira pesca não gasta isca")
	check((state.get("progress").seen as Dictionary).has("lake_tip:personality"), "a parte do personagem foi vista")
	await _frames(4)
	_advance(0.3)
	check(str(game.get("phase")) == "play" and _now() == "aim" and not bool(game.call("almanac_open")), "a aula termina pescando mais (%s)" % str(game.get("phase")))
	_click("LakeExit")
	await _restored()


## Quem já sabia pescar vê só a parte do personagem, depois do próximo peixe; "Pular" fecha.
func _test_veteran() -> void:
	await _reset()
	(state.get("progress").seen as Dictionary).erase("lake_tip:personality")
	await _open()
	var guide: Node = game.get("guide")
	check(not bool(guide.get("active")), "quem já fez não vê a aula de novo")
	_cast()
	if not await _attract_and_hook():
		return
	_fight()
	_land()
	for i in 120:
		_advance()
	check(str(guide.get("phase")) == "nature", "a parte do personagem aparece no cartão (%s)" % str(guide.get("phase")))
	await _frames()
	_tap((guide.get("skip_rect") as Rect2).get_center())
	_advance(0.3)
	check(not bool(guide.get("active")) and (state.get("progress").seen as Dictionary).has("lake_tip:personality"), "Pular fecha a aula")
	_click("LakeExit")
	await _restored()


## "?" da folha: a aula de novo, sem gastar isca nem ganhar peixe.
func _test_replay() -> void:
	await _reset()
	await _open()
	_advance(0.2)
	_click("Bench_bait")
	await _frames(4)
	_click("BoxHelp")
	await _frames()
	_advance(0.3)
	var guide: Node = game.get("guide")
	check(bool(guide.get("active")) and bool(game.get("practice")), "o ? refaz a aula")
	var baits := _count("bait_worm")
	var fish := _fish_total()
	var casts := int(_fishing().get("seq"))
	_lesson()
	check(not bool(guide.get("active")), "a aula revista termina")
	check(_count("bait_worm") == baits and _fish_total() == fish, "sem gasto e sem prêmio")
	await _frames(4)
	_advance(0.3)
	check(not bool(game.get("practice")) and int(_fishing().get("seq")) == casts + 1, "depois volta à pesca de verdade")
	_click("LakeExit")
	await _restored()


## Cada golpe é explicado uma vez só, congelando até a pessoa fazer.
func _test_tips() -> void:
	await _reset()
	await _open()
	_cast()
	if not await _attract_and_hook():
		return
	(state.get("progress").seen as Dictionary).erase("lake_tip:jump")
	var guide: Node = game.get("guide")
	_press(Vector2(180, 620))
	guide.call("event", {"type": "warn", "kind": "jump"})
	check(str(guide.get("tip")) == "jump", "a dica do salto aparece")
	var time := float(_run_of().get("time"))
	_advance(1.0)
	check(is_equal_approx(float(_run_of().get("time")), time), "o tempo congela na dica")
	_lift()
	_advance(0.3)
	check(str(guide.get("tip")) == "" and float(_run_of().get("time")) > time, "fez: segue o jogo")
	guide.call("event", {"type": "warn", "kind": "jump"})
	check(str(guide.get("tip")) == "", "cada dica uma vez só")
	_click("LakeExit")
	await _frames()
	_click("ConfirmEnd")
	await _restored()


## As dicas chegam antes: ver o peixe, tocar nele enquanto mira, e o motivo quando escapa.
func _test_tips_screen() -> void:
	await _reset()
	_fishing().set("known", {})
	_fishing().set("records", {})
	_fishing().set("met", {})
	await _open()
	for i in 90:
		_advance()
	var met: Dictionary = _fishing().get("met")
	check(not met.is_empty(), "o peixe visto por um segundo fica anotado")
	var stage: Node = game.get("stage")
	var index := -1
	var at := Vector2.ZERO
	for i in (_run_of().get("fish") as Array).size():
		var view: Node2D = stage.call("fish_view", i)
		if view.visible and int(game.call("_fish_at", view.position)) == i:
			index = i
			at = view.position
			break
	check(index >= 0, "há um peixe para tocar")
	if index < 0:
		return
	_press(at)
	_lift()
	await _frames()
	var almanac := load("res://scripts/ui/fish_almanac.gd") as GDScript
	var book: Node = almanac.call("current")
	check(book != null and _now() == "aim", "tocar no peixe abre o almanaque e não lança")
	if book == null:
		return
	check(str(book.get("page_id")) == str(((_run_of().get("fish") as Array)[index] as RefCounted).get("id")), "direto na página dele")
	_advance(0.5)
	check(_now() == "aim", "a lagoa espera o livro")
	(book.find_child("AlmanacBack", true, false).get_meta("on_tap") as Callable).call()
	await _frames()
	check(almanac.call("current") == null and _now() == "aim", "o voltar devolve à mesma mira")
	# Arrastar a partir de um peixe continua mirando.
	_advance(0.1)
	var view: Node2D = stage.call("fish_view", index)
	_press(view.position)
	_advance(0.1)
	_drag(40.0)
	_advance(0.2)
	_lift()
	check(_now() == "cast", "arrastar do peixe lança (%s)" % _now())
	# Escapou: o balão diz por quê e leva à página.
	var hud: Node = game.get("hud")
	hud.call("say_dog", "A linha ficou vermelha: solte antes", "fish_lambari")
	game.call("advance", 0.3)
	var see := game.find_child("LakeTipSee", true, false) as Button
	check(see.visible, "Ver dica aparece")
	see.pressed.emit()
	await _frames(4)
	var opened: Node = (load("res://scripts/ui/fish_almanac.gd") as GDScript).call("current")
	check(opened != null and str(opened.get("page_id")) == "fish_lambari", "Ver dica abre a página")
	(load("res://scripts/ui/fish_almanac.gd") as GDScript).call("close")
	await _frames(4)
	_click("LakeExit")
	await _frames()
	if _running():
		_click("ConfirmEnd")
	await _restored()


func _test_no_bait() -> void:
	await _reset(0)
	await _open()
	_advance(0.2)
	var title := game.find_child("BoxTitle", true, false) as Label
	check(title != null and title.text == "Escolha a isca", "sem isca a folha da isca abre")
	check(game.find_child("Go_bait_worm", true, false) != null, "sem isca há o botão Ir")
	check(str((game.find_child("Bench_bait", true, false) as Button).get_meta("value")) == "Acabou!", "o botão Isca avisa")
	_press(Vector2(180, 200))
	_lift()
	check(_now() == "aim", "com a folha aberta o toque não lança")
	_click("BoxClose")
	await _frames()
	_advance(0.2)
	check(_running() and game.find_child("TackleBox", true, false) == null, "fechar a folha deixa a bancadinha")
	_press(Vector2(180, 500))
	_advance(0.2)
	_drag(30.0)
	_lift()
	check(_now() == "aim", "sem isca nada é lançado")
	_click("Bench_bait")
	_click("Go_bait_worm")
	await _restored()


## O peixe dourado já mordeu hoje e a minhoca gorda ficou escolhida: a lagoa abre assim mesmo, com outra isca.
func _test_golden_rest() -> void:
	await _reset(4)
	var week: RefCounted = state.get("week")
	var inventory: RefCounted = state.get("inventory")
	inventory.call("add", "golden_worm", 2)
	check(str(state.call("choose_bait", "golden_worm")) == "", "antes da mordida a minhoca gorda pode ser escolhida")
	await _open()
	check(game != null and str(_run_of().get("plan").bait) == "golden_worm", "sem mordida hoje, a linha é a do dourado")
	if game == null:
		return
	# Mordeu e escapou: a próxima linha sai com a minhoca comum, sem sair da lagoa.
	week.set("golden_day", state.call("week_day"))
	game.call("new_round")
	check(_running() and str(game.get("phase")) == "play" and str(_run_of().get("plan").bait) == "bait_worm", "depois da mordida dá para pescar mais")
	_lake().call("cancel")
	await _frames()
	_fishing().set("bait", "golden_worm")
	await _open()
	if game == null:
		return
	_advance(0.2)
	check(_running() and str(game.get("phase")) == "play" and _now() == "aim", "a lagoa abre depois da mordida do dourado")
	check(str(_fishing().get("bait")) == "bait_worm" and str(_run_of().get("plan").bait) == "bait_worm", "a minhoca comum entra sozinha")
	check(_count("golden_worm") == 2 and _count("bait_worm") == 4, "trocar não gasta nada")
	_click("Bench_bait")
	await _frames(4)
	var row := game.find_child("Bait_golden_worm", true, false) as Button
	check(row != null and bool(row.get_meta("locked")), "a minhoca gorda aparece trancada")
	if row != null:
		check((row.find_child("Note", true, false) as Label).text == "Só volta amanhã", "e diz quando volta")
		_click_at(row.get_global_rect().get_center())
		await _frames(4)
		check(_running() and str(_fishing().get("bait")) == "bait_worm", "tocar nela não tira ninguém da lagoa")
	_click("BoxClose")
	await _frames()
	_advance(0.2)
	_press(Vector2(180, 560))
	_advance(0.2)
	_drag(30.0)
	_advance(0.2)
	_lift()
	check(_now() != "aim", "com a isca comum a linha é lançada")
	_click("LakeExit")
	await _restored()
	# Só a minhoca gorda na mão: a folha da isca abre, ninguém é mandado embora.
	inventory.call("remove", "bait_worm", 4)
	_fishing().set("bait", "golden_worm")
	await _open()
	if game == null:
		return
	_advance(0.2)
	check(_running() and game.find_child("BoxTitle", true, false) != null, "sem outra isca abre a folha da isca")
	_click("BoxClose")
	await _frames()
	_advance(0.2)
	check(_running() and str((game.find_child("Bench_bait", true, false) as Button).get_meta("value")) == "Acabou!", "fechar deixa a bancadinha")
	_lake().call("cancel")
	await _frames()
	# No dia seguinte ela vale de novo.
	week.set("golden_day", int(state.call("week_day")) - 1)
	check(str(state.call("choose_bait", "golden_worm")) == "" and str(state.call("lake_cast_error", "")) == "", "amanhã a minhoca gorda volta")
	week.set("golden_day", -1)


## DEV → Pesca → "Testar um peixe": cada peixe vem na hora, num save sem vara, sem isca e no começo da história.
func _test_trial() -> void:
	await _reset(0)
	_fishing().call("reset")
	state.call("dev_content_day", 1)
	var before := JSON.stringify([_fishing().call("to_dict"), (state.get("inventory") as RefCounted).call("to_dict"), state.get("coins")])
	var panel := load("res://scripts/ui/dev_panel.gd") as GDScript
	panel.set("_page", "fishing")
	var db: Node = root.get_node("Database")
	var ids: Array = db.fishing.fish.keys() + db.fishing.legends.keys()
	var fresh: Array = (load("res://scripts/state/lake_fishing.gd") as GDScript).call("data").duel.species.keys()
	for hooked: bool in [true, false]:
		for id: String in (ids if hooked else ["fish_tambaqui", "fish_poraque", "fish_golden", "legend_vovo"]):
			root.get_node("Events").emit_signal("sheet_requested", "Ferramentas DEV", panel.call("panel"))
			await _frames()
			var mode := main.find_child("TrialHooked" if hooked else "TrialBait", true, false) as Button
			if mode == null:
				check(false, "modo do teste ausente")
				return
			mode.pressed.emit()
			await _frames()
			var button := main.find_child("Try_" + id, true, false) as Button
			check(button != null and bool(button.get_meta("new_fight")) == (id in fresh), "a lista separa a briga nova: " + id)
			if button == null:
				continue
			button.pressed.emit()
			await _frames()
			game = _lake()
			check(game != null and _running(), "o teste abre a lagoa: " + id)
			if game == null:
				continue
			game.set("manual", true)
			game.set_process(false)
			var run := _run_of()
			check((run.get("fish") as Array).size() == 1 and str(run.get("fish")[0].id) == id, "só ele na água: " + id)
			check(_now() == ("fight" if hooked else "aim"), "%s começa certo (%s)" % [id, _now()])
			if hooked:
				check((run.get("duel") != null) == (id in fresh) and is_instance_valid(game.get("duel_view")) == (id in fresh), "a briga certa: " + id)
				check(not bool(run.get("holding")), "o dedo começa fora: " + id)
			_advance(0.5)
			if id == "fish_tambaqui" and hooked:
				# Perdeu: outro igual. Pegou: cartão e "Pescar mais" traz outro igual.
				for final: String in ["escaped", "caught"]:
					run = _run_of()
					run.call("_set_state", final)
					run.call("_emit", final)
					_advance(9.0 if final == "escaped" else 4.0)
					await _frames()
					if final == "caught":
						check(str(game.get("phase")) == "card", "pegou: cartão do teste")
						_click("ResultAgain")
						await _frames()
					check(_run_of() != run and _now() == "fight" and str(_run_of().get("fish")[0].id) == id, "vem outro igual depois de " + final)
			game.call("leave")
			await _frames()
			check(main.find_child("Try_" + id, true, false) != null, "sair volta para a lista")
	check(JSON.stringify([_fishing().call("to_dict"), (state.get("inventory") as RefCounted).call("to_dict"), state.get("coins")]) == before, "nada foi gasto nem guardado")
	root.get_node("Events").emit_signal("sheet_close_requested")
	await _frames()


## A bancadinha: três botões com nome; tocar neles abre só aquela escolha e nunca lança a linha.
func _test_bench() -> void:
	await _reset()
	state.call("dev_give_rod", "reel_rod")
	(state.get("inventory") as RefCounted).call("add", "bait_dough", 3)
	state.call("choose_rod", "bamboo_rod")
	await _open()
	_advance(0.2)
	var bench := game.get("bench") as Control
	var baits := _count("bait_worm")
	check(bench.visible, "a bancadinha aparece mirando")
	for kind: String in ["rod", "bait", "piece"]:
		var button := game.find_child("Bench_" + kind, true, false) as Button
		var rect := button.get_global_rect()
		check(rect.size.x >= 100.0 and rect.size.y >= 80.0 and rect.end.y <= 780.0 - 24.0, "botão grande e acima da borda: " + str(rect))
		# Toque de verdade: o botão abre a folha e a lagoa não lança.
		_press(rect.get_center())
		_advance(0.1)
		_lift()
		await _frames()
		_advance(0.2)
		check(_now() == "aim", "tocar na bancadinha não lança (" + kind + ")")
		var sheet := game.find_child("TackleBox", true, false)
		check(sheet != null and str(sheet.get("kind")) == kind, "abre só a escolha " + kind)
		var behind := (_run_of().get("fish") as Array).size()
		for i in behind:
			var fish_at: Vector2 = (game.get("stage") as Node).call("fish_view", i).get("position")
			game.call("_finger_down", 0, fish_at * float(game.get("_k")) + game.global_position)
			check(int(game.get("_finger")) == -1, "o toque na folha não atravessa até o peixe")
		if sheet != null:
			check((game.find_child("BoxPanel", true, false) as Control).get_global_rect().end.y <= 780.0 - 24.0, "a folha fica acima da borda")
			_click("BoxClose")
			await _frames()
			_advance(0.2)
	_click("Bench_rod")
	await _frames(4)
	check((game.find_child("Rod_angler_rod", true, false) as Button).get_meta("locked"), "vara que não tem vem trancada")
	check(game.find_child("Who", true, false) != null, "quem pode aparecer")
	_click_at((game.find_child("Rod_reel_rod", true, false) as Control).get_global_rect().get_center())
	await _frames(4)
	_advance(0.2)
	check(str(state.call("current_rod")) == "reel_rod" and game.find_child("TackleBox", true, false) == null, "um toque escolhe e fecha")
	_click("Bench_bait")
	await _frames(4)
	_click("Bait_bait_dough")
	await _frames()
	_advance(0.2)
	check(str(_fishing().get("bait")) == "bait_dough" and _now() == "aim", "isca trocada, ainda mirando")
	check(str((game.find_child("Bench_bait", true, false) as Button).get_meta("value")) == "Massa ×3", "o botão diz a isca")
	check(_count("bait_worm") == baits, "nada foi gasto")
	_cast()
	_advance(0.1)
	check(not bench.visible, "lançou: a bancadinha some")
	_click("LakeExit")
	await _restored()


## Quem dá pulinhos sem parar, com o dedo tremendo (toque de verdade), fisga no próprio pulinho e nunca espanta.
func _test_hops() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var fish: RefCounted = null
	for attempt in 12:
		await _reset()
		await _open()
		for one: RefCounted in _run_of().get("fish"):
			if one.get("present") and one.get("ok") and str(one.get("likes")) == "hops":
				fish = one
		if fish != null:
			break
	check(fish != null, "há um lambari na água")
	if fish == null:
		return
	_press(Vector2(180, 560))
	_advance(0.1)
	_drag((float((fish.get("pos") as Vector2).x) - float(_run_of().get("aim_x"))) / 1.5)
	_advance(0.1)
	_lift()
	for i in 240:
		_advance()
		if _now() == "lure":
			break
	check(_now() == "lure", "a isca desce sozinha e para (%s)" % _now())
	_press(Vector2(180, 560))
	var t := 0.0
	var gone := false
	for i in 60 * 40:
		if _now() in ["fight", "net"]:
			break
		t += 1.0 / 60.0
		var want := 560.0 - 16.0 * sin(TAU * t / 0.75)
		var side := 0.0
		if _now() == "lure":
			side = clampf((float((fish.get("pos") as Vector2).x) - float((_run_of().get("lure") as Vector2).x)) / 60.0, -1.0, 1.0)
		_drag(side + rng.randf_range(-1.0, 1.0), want - _at.y + rng.randf_range(-1.2, 1.2))
		_advance()
		gone = gone or str(fish.get("state")) == "leave" or not bool(fish.get("present"))
	_lift()
	check(_now() == "fight", "os pulinhos fisgam sem largar o dedo (%s, ? %.2f)" % [_now(), float(fish.get("interest"))])
	check(int(_run_of().get("misses")) == 0 and not gone, "nunca espanta nem perde a hora")
	_click("LakeExit")
	await _frames()
	_click("ConfirmEnd")
	await _restored()


## Quem já fez a aula vê uma vez a folha "Mudou": a lagoa espera, um toque fecha.
func _test_changed() -> void:
	await _reset()
	(state.get("progress").seen as Dictionary).erase("ui:lake_control_2")
	await _open()
	_advance(0.6)
	var guide: Node = game.get("guide")
	var balloon := game.find_child("GuideBalloon", true, false)
	check(bool(guide.call("showing")) and str(balloon.get_meta("phase")) == "changed", "a folha Mudou aparece")
	var time := float(_run_of().get("time"))
	_advance(1.0)
	check(is_equal_approx(float(_run_of().get("time")), time), "a lagoa espera a folha")
	_tap(Vector2(180, 400))
	_advance(0.3)
	check(not bool(guide.call("showing")) and _now() == "aim" and float(_run_of().get("time")) > time, "um toque fecha e nada é lançado")
	check((state.get("progress").seen as Dictionary).has("ui:lake_control_2"), "fica anotada")
	_click("LakeExit")
	await _restored()
	await _open()
	_advance(0.6)
	check(not bool((game.get("guide") as Node).call("showing")), "só uma vez")
	_click("LakeExit")
	await _restored()


func _test_full_fridge() -> void:
	await _reset()
	(state.get("inventory") as RefCounted).call("add", "fish_cara", 999)
	await _open()
	var before := _fish_total()
	_cast()
	if not await _attract_and_hook():
		return
	_fight()
	_land()
	check(str(game.get("phase")) == "card" and game.find_child("ResultRoom", true, false) != null, "geladeira cheia: abrir espaço ou soltar")
	check(_fish_total() == before, "nada entra com a geladeira cheia")
	_click("ResultRelease")
	await _frames()
	_advance(0.2)
	check((_fishing().get("cast") as Dictionary).get("pending_result", null) == null, "soltar limpa o peixe que esperava")
	check(_fish_total() == before, "soltar não entrega")
	_click("LakeExit")
	await _restored()
