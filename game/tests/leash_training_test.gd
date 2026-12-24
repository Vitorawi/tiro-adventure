extends SceneTree
## Treino na coleira + física única do minijogo + começo calmo da Praça:
##  - a física (pulo, pulo duplo, abaixar) é a mesma da tela, do robô e do `validate` (mesma entrada, mesmo resultado);
##  - o treino ensina pular, agachar e pulo duplo, congela o primeiro obstáculo, não dá para perder, conta `leash_training`;
##  - o primeiro passeio (até a Praça) é calmo (só obstáculos e petiscos) e a Pipoca só vem depois de apresentada.
##   godot --headless --path game -s res://tests/leash_training_test.gd

const T0 := 1791936000.0
const DT := 1.0 / 30.0

var failures := 0
var state: Node
var db: Node
var main: Control
var rules: GDScript
var leash: GDScript


func _initialize() -> void:
	_run.call_deferred()
	create_timer(240.0).timeout.connect(func() -> void:
		push_error("LEASH TRAINING: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("LEASH TRAINING: " + message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func _fresh() -> void:
	state.set("test_time", T0)
	state.set("unlimited_storage", false)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = "teething"
	for id: String in ["main_2_order", "nina_meet", "nina_walk", "park_leash"]:
		state.get("progress").claimed_quests[id] = true
	state.get("progress").stats["walk"] = 10
	state.call("dev_skip_leash_hints")
	_rest()


func _rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


func _quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


func game() -> Control:
	return leash.call("running") as Control


func step(walk: Control, seconds: float = DT) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)
	walk.call("tick", seconds)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	db = root.get_node("Database")
	rules = load("res://scripts/state/leash_rules.gd")
	leash = load("res://scripts/ui/leash_walk.gd")
	Motion.reduced = true
	root.size = Vector2i(360, 780)
	await frames(2)
	_fresh()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(4)
	_quiet()
	_physics()
	_validate_with_inputs()
	_story_data()
	await _training_flow()
	await _first_walk_calm()
	_friend_gate()
	print("LEASH TRAINING: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


# --- Física pura ---------------------------------------------------------------------------------------------------

func _grade(fam: String, need: String, acts: Array, hw: float = 0.2) -> String:
	var event := {"t": 0.5, "kind": "obstacle", "id": "x", "fam": fam, "need": need}
	var inputs: Array = []
	for act: Dictionary in acts:
		inputs.append({"t": 0.5 * 40.0 + float(act.t), "act": act.act})
	return str(rules.call("grade_inputs", event, 40.0, inputs, hw, db.get("leash")))


func _physics() -> void:
	var game: Dictionary = db.get("leash").game
	# Alturas: pulo simples = 1 pulo; duplo no ápice bem mais alto.
	var m: Dictionary = rules.call("motion_new")
	rules.call("motion_tap", m, game)
	var peak := 0.0
	var air_time := 0.0
	for n in 400:
		rules.call("motion_step", m, rules.MOTION_STEP, game)
		peak = maxf(peak, float(m.h))
		if float(m.h) > 0.0:
			air_time += rules.MOTION_STEP
	check(absf(peak - 1.0) < 0.03, "pulo simples chega a 1,0 (%s)" % peak)
	check(absf(air_time - float(game.jump_seconds)) < 0.05, "tempo no ar = jump_seconds (%s)" % air_time)
	check(air_time >= 0.8, "o pulo simples fica no ar pelo menos 0,8 s (%s)" % air_time)
	check(float(game.jump_seconds) >= 0.8, "o pulo é firme mas longo (>= 0,8 s)")
	m = rules.call("motion_new")
	rules.call("motion_tap", m, game)
	var second := 0.0
	for n in 45:
		rules.call("motion_step", m, rules.MOTION_STEP, game)
	var height_at_tap := float(m.h)
	check(bool(rules.call("motion_tap", m, game)), "toque no ar vira pulo duplo")
	peak = 0.0
	for n in 400:
		rules.call("motion_step", m, rules.MOTION_STEP, game)
		peak = maxf(peak, float(m.h))
	check(peak >= 1.6, "pulo duplo no ápice passa de 1,6 pulos (%s)" % peak)
	var dm: Dictionary = rules.call("motion_new")
	rules.call("motion_tap", dm, game)
	var dair := 0.0
	var tapped := false
	while dair < 5.0:
		rules.call("motion_step", dm, rules.MOTION_STEP, game)
		dair += rules.MOTION_STEP
		if not tapped and dair >= 0.3:
			tapped = true
			rules.call("motion_tap", dm, game)
		if bool(rules.call("on_ground", dm)):
			break
	check(dair >= 1.15 and dair <= 1.7, "pulo duplo fica no ar de 1,15 a 1,7 s (%s)" % dair)
	check(height_at_tap > 0.5, "o segundo toque veio com o Tiro lá em cima (%s)" % height_at_tap)
	# O segundo toque no ar sempre vira pulo duplo, em qualquer momento do salto (sem janela escondida que engula o toque).
	var swallowed := 0
	for n in range(2, 80):
		var test_m: Dictionary = rules.call("motion_new")
		rules.call("motion_tap", test_m, game)
		for k in n:
			rules.call("motion_step", test_m, rules.MOTION_STEP, game)
		if float(test_m.h) > 0.0 and float(test_m.vy) != 0.0 and not bool(rules.call("motion_tap", test_m, game)):
			swallowed += 1
	check(swallowed == 0, "nenhum toque no ar é engolido (%d)" % swallowed)
	var third: Dictionary = rules.call("motion_new")
	rules.call("motion_tap", third, game)
	rules.call("motion_step", third, 0.2, game)
	rules.call("motion_tap", third, game)
	check(not bool(rules.call("motion_tap", third, game)), "só um pulo duplo por salto")
	# Cada obstáculo pede o seu movimento.
	check(_grade("low", "jump", []) == "miss", "obstáculo baixo sem pular = bate")
	check(_grade("low", "jump", [{"t": -0.5, "act": "tap"}]) != "miss", "obstáculo baixo: um pulo passa")
	check(_grade("high", "double", [{"t": -0.5, "act": "tap"}]) == "miss", "obstáculo alto só com pulo simples = bate")
	check(_grade("high", "double", [{"t": -0.65, "act": "tap"}, {"t": -0.3, "act": "tap"}]) != "miss", "obstáculo alto: pulo duplo passa")
	check(_grade("air", "duck", [{"t": -0.5, "act": "tap"}]) == "miss", "galho: pular não adianta")
	check(_grade("air", "duck", []) == "miss", "galho sem agachar = bate")
	check(_grade("air", "duck", [{"t": -0.45, "act": "duck"}, {"t": 0.4, "act": "up"}]) != "miss", "galho: segurar Agachar até passar")
	check(_grade("air", "duck", [{"t": -0.45, "act": "duck"}, {"t": 0.0, "act": "up"}]) == "miss", "galho: soltar o Agachar no meio bate")
	check(_grade("air", "duck", [{"t": -0.45, "act": "duck"}, {"t": -0.3, "act": "up"}]) == "miss", "galho: só um toquinho no Agachar não chega")
	check(_grade("air", "duck", [{"t": -3.0, "act": "duck"}, {"t": 0.4, "act": "up"}]) != "miss", "galho: segurar o botão desde antes também passa")
	check(_grade("low", "jump", [{"t": -0.5, "act": "tap"}]) == _grade("low", "jump", [{"t": -0.5, "act": "tap"}]), "mesma entrada, mesmo resultado")
	# Pular cedo ainda passa (janela larga): de ~0,3 s a ~0,55 s antes do obstáculo.
	for early in [-0.3, -0.4, -0.5, -0.55]:
		check(_grade("low", "jump", [{"t": early, "act": "tap"}]) != "miss", "pulo simples tolera pular %s s antes" % early)
	check(_grade("low", "jump", [{"t": -0.1, "act": "tap"}]) == "miss", "pular em cima da hora bate")
	# Pulo duplo: aperta o botão no ar a qualquer momento e sempre sai.
	var dmm: Dictionary = rules.call("motion_new")
	rules.call("motion_tap", dmm, game)
	var air_swallowed := 0
	for n in range(1, 110):
		var q: Dictionary = rules.call("motion_new")
		rules.call("motion_tap", q, game)
		for kk in n:
			rules.call("motion_step", q, rules.MOTION_STEP, game)
		if not bool(rules.call("on_ground", q)) and not bool(rules.call("motion_tap", q, game)):
			air_swallowed += 1
	check(air_swallowed == 0, "no ar o toque em Pular sempre vira pulo duplo (%d engolidos)" % air_swallowed)
	# Agachar: fica agachado enquanto segura, e um toque curto agacha pelo mínimo.
	var cm: Dictionary = rules.call("motion_new")
	rules.call("motion_duck", cm, game)
	rules.call("motion_step", cm, rules.MOTION_STEP, game)
	check(float(cm.duck) > 0.0, "apertar Agachar no chão agacha")
	for n in 600:
		rules.call("motion_step", cm, rules.MOTION_STEP, game)
	check(float(cm.duck) > 0.0, "segurando, fica agachado por 5 s")
	rules.call("motion_release", cm)
	rules.call("motion_step", cm, rules.MOTION_STEP, game)
	check(float(cm.duck) == 0.0, "soltando depois do mínimo, levanta")
	var tm: Dictionary = rules.call("motion_new")
	rules.call("motion_duck", tm, game)
	rules.call("motion_release", tm)
	rules.call("motion_step", tm, rules.MOTION_STEP, game)
	check(float(tm.duck) > 0.0, "toque curto ainda agacha (mínimo)")
	for n in 60:
		rules.call("motion_step", tm, rules.MOTION_STEP, game)
	check(float(tm.duck) == 0.0, "e levanta depois de 0,3 s")
	# No ar, apertar Agachar desce rápido e agacha ao pousar se ainda segura.
	var am: Dictionary = rules.call("motion_new")
	rules.call("motion_tap", am, game)
	for n in 30:
		rules.call("motion_step", am, rules.MOTION_STEP, game)
	rules.call("motion_duck", am, game)
	var landed_at := -1
	for n in 90:
		rules.call("motion_step", am, rules.MOTION_STEP, game)
		if bool(rules.call("on_ground", am)):
			landed_at = n
			break
	check(landed_at >= 0 and landed_at < 40, "no ar o Agachar desce rápido (%d passos)" % landed_at)
	check(float(am.duck) > 0.0, "e agacha ao tocar o chão porque ainda segura")


func _validate_with_inputs() -> void:
	var leash_cfg: Dictionary = db.get("leash")
	var plan := {"duration": 40, "hit_window": 0.2, "level": 1, "events": [
		{"i": 0, "t": 0.25, "kind": "obstacle", "id": "bench", "fam": "high", "need": "double"},
		{"i": 1, "t": 0.5, "kind": "obstacle", "id": "puddle", "fam": "low", "need": "jump"}]}
	var report := {"elapsed": 42.0, "results": {"0": "perfect"}, "dug": [], "held": [], "powers": [], "greeted": [], "level": 1, "inputs": []}
	var total: Dictionary = rules.call("tally", plan, report, leash_cfg)
	report["score"] = total.score
	report["max_combo"] = total.max_combo
	check(str(rules.call("validate", plan, report, leash_cfg)) != "", "relatório que diz ter passado o banco sem ter tocado é recusado")
	report["inputs"] = [{"t": 10.0 - 0.65, "act": "tap"}, {"t": 10.0 - 0.30, "act": "tap"}]
	check(str(rules.call("validate", plan, report, leash_cfg)) == "", "com os toques do pulo duplo o relatório vale: " + str(rules.call("validate", plan, report, leash_cfg)))
	report["inputs"] = [{"t": 10.0 - 0.40, "act": "tap"}]
	check(str(rules.call("validate", plan, report, leash_cfg)) != "", "um pulo simples não explica o obstáculo alto")
	report["inputs"] = [{"t": 10.0 - 0.65, "act": "swipe"}]
	check(str(rules.call("validate", plan, report, leash_cfg)) != "", "o gesto antigo (swipe) não existe mais")
	report["inputs"] = [{"t": "x", "act": "tap"}]
	check(str(rules.call("validate", plan, report, leash_cfg)) != "", "toques inválidos são recusados")
	# Relatório sem toques gravados (DEV, robô de economia) continua valendo.
	report.erase("inputs")
	check(str(rules.call("validate", plan, report, leash_cfg)) == "", "sem toques gravados nada a conferir")


# --- História e dados ----------------------------------------------------------------------------------------------

func _story_data() -> void:
	var quests: Dictionary = db.get("quests")
	var ch12: Array = []
	var ch13: Array = []
	for id: String in quests:
		var q: Dictionary = quests[id]
		if q.get("kind", "") == "main" and int(q.get("chapter", 0)) == 12:
			ch12.append([int(q.order), id])
		if q.get("kind", "") == "main" and int(q.get("chapter", 0)) == 13:
			ch13.append([int(q.order), id])
	ch12.sort()
	ch13.sort()
	check(ch12.map(func(a: Array) -> String: return a[1]) == ["park_leash", "park_training", "park_tour", "park_meet_nina", "park_first_walk", "park_chest", "park_photo"], "capítulo 12: coleira, ida até a Praça, passeio pela Praça, Nina, primeiro passeio, coragem, foto (%s)" % [ch12])
	check(ch13.map(func(a: Array) -> String: return a[1]).slice(0, 2) == ["park_goal", "park_pipoca"], "capítulo 13 começa pelo Para crescer e pela Pipoca (%s)" % [ch13])
	check(not quests.has("park_loop_walk") and str(quests.park_training.goals[0].key) == "leash_training" and str(quests.park_training.go.leash) == "training", "a ida a pé até a Praça é o treino (passo Até a Praça)")
	check(db.get("worlds").park.requirements.stats.leash_training == 1 and not db.get("worlds").park.requirements.stats.has("leash_walk:to_park"), "a Praça abre pela ida (leash_training)")
	check(str(quests.nina_walk.goals[0].key) == "walk:park_loop" and bool(quests.nina_walk.get("auto_claim", false)), "o passeio é pedido pela Nina (junto ou deixando ir) e se entrega sozinho")
	check(str(quests.park_first_walk.go.leash) == "park_loop" and str(quests.park_first_walk.shared_with) == "nina_walk", "o passo da história aponta para o passeio da Nina")
	check(not (db.get("leash").story_events as Dictionary).has("pipoca_meet"), "a Pipoca não pula mais dentro do minijogo")
	var cfg: Dictionary = db.get("leash")
	check(not cfg.has("tutorial"), "o tutorial antigo do primeiro passeio saiu")
	var walks: Dictionary = db.get("walks").walks
	check(not walks.has("to_park"), "a ida até a Praça saiu: só há um primeiro passeio")
	var first: Dictionary = walks.park_loop.leash.first
	check((first.scares as Array).is_empty() and int(first.scents) == 0 and str(first.friend) == "", "o primeiro passeio não tem susto, cheiro nem amigo")
	check(int(walks.park_loop.leash.scents) > 0 and not (walks.park_loop.leash.scares as Array).is_empty(), "a Volta na praça (a partir da 2ª) traz cheiro e susto")
	check(not cfg.training.has("route"), "o treino não emenda em passeio nenhum")
	# Em toda semente o primeiro passeio tem pular, agachar e pulo duplo.
	var block: Dictionary = (walks.park_loop.leash as Dictionary).merged(first, true)
	var missing := 0
	for seed_value in 300:
		var made: Dictionary = rules.call("plan", block, cfg, seed_value * 7919 + 13, {}, false, {}, false, "park_loop", 0, 1)
		var needs: Array = []
		for event: Dictionary in made.events:
			if str(event.kind) == "obstacle" and str(event.need) not in needs:
				needs.append(str(event.need))
		if "jump" not in needs or "duck" not in needs or "double" not in needs:
			missing += 1
	check(missing == 0, "toda semente tem os três tipos de obstáculo (%d sem)" % missing)


# --- Treino na tela (percurso de plataforma, paradas com a mãozinha) ------------------------------------------------

func _point(target: Control) -> Vector2:
	return root.get_final_transform() * (target.get_global_transform_with_canvas() * (target.size * 0.5))


func _touch(walk: Control, kind: String, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0 if kind == "jump" else 1
	event.pressed = down
	event.position = _point(walk.get("_pad_jump" if kind == "jump" else "_pad_duck") as Control)
	root.push_input(event, true)


func _click(target: Control) -> void:
	check(target != null and target.is_visible_in_tree(), "alvo do toque na tela")
	if target == null:
		return
	var point := _point(target)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		event.global_position = point
		root.push_input(event)
	await frames(2)


func _open_training() -> Control:
	leash.call("start_training")
	await frames(3)
	var walk := game()
	if walk != null:
		walk.set("manual", true)
		walk.set_process(false)
		walk.call("tick", 0.0)
	return walk


func _until_stop(walk: Control, limit: int = 1500) -> bool:
	for i in limit:
		if str(walk.get("state")) == "tutorial":
			return true
		if str(walk.get("state")) == "training_done":
			return false
		step(walk)
	return false


## O X do canto pergunta antes, e Continuar volta à mesma parada.
func _leave_button(walk: Control) -> void:
	var finish := walk.get("_finish") as Control
	check(finish.visible and finish.size.x >= 44.0 and finish.size.y >= 44.0, "no treino tem o X para sair")
	check(not (walk.get("_tut_panel") as Control).get_global_rect().intersects(finish.get_global_rect()), "o balão não cobre o X")
	await _click(finish)
	check(bool(walk.get("confirming")), "o X pergunta antes de sair")
	check("treino" in (walk.find_child("ConfirmTitle", true, false) as Label).text, "Parar o treino?")
	await _click(walk.find_child("ConfirmKeep", true, false) as Control)
	check(game() == walk and not bool(walk.get("confirming")) and str(walk.get("state")) == "tutorial", "Continuar volta à mesma parada")
	for n in 30:
		step(walk)


func _training_flow() -> void:
	_fresh()
	var energy_before := float(state.get("dog").needs.energy)
	check(not bool(state.call("leash_training_done")), "treino ainda não feito")
	var walk := await _open_training()
	check(walk != null and bool(walk.get("_training")) and bool(walk.get("_arrival")), "a primeira vez é a ida até a Praça")
	if walk == null:
		return
	check(float(state.get("dog").needs.energy) == energy_before, "o treino não gasta energia")
	check(walk.find_child("TutorialDots", true, false) != null, "bolinhas das lições no alto")
	check(not (walk.find_child("Paw_0", true, false) as CanvasItem).visible, "o placar do passeio fica de fora")
	var run: RefCounted = walk.get("run")
	var lessons: Array = walk.call("world_data").lessons
	var needs: Array[String] = []
	var texts: Array[String] = []
	var stops := 0
	var guided_hurts := 0
	var guided_until := -1.0
	var quase := false
	var guard := 0
	while is_instance_valid(walk) and str(walk.get("state")) != "training_done" and guard < 9000:
		guard += 1
		if str(walk.get("state")) == "tutorial":
			stops += 1
			var need := str(walk.get("_tut_wait"))
			needs.append(need)
			var panel := walk.get("_tut_panel") as Control
			var hand := walk.get("_hand") as Control
			var label := walk.get("_tut_label") as Label
			texts.append(label.text)
			check(panel.visible and hand.visible and label.text != "", "parada %d: balão e mão na tela" % stops)
			check(label.get_global_rect().size.y <= panel.get_global_rect().size.y + 1.0, "o texto cabe no balão")
			check(panel.get_global_rect().position.x >= 0.0 and panel.get_global_rect().end.x <= 360.0, "balão dentro da tela")
			check(not panel.get_global_rect().intersects((walk.find_child("TutorialDots", true, false) as Control).get_global_rect()), "balão abaixo das bolinhas")
			var at := float(run.x)
			for n in 20:
				step(walk)
			check(is_equal_approx(float(run.x), at), "o mundo espera o gesto (parada %d)" % stops)
			if stops == 1:
				_touch(walk, "duck", true)
				step(walk)
				_touch(walk, "duck", false)
				step(walk)
				check(str(walk.get("state")) == "tutorial" and not bool(run.get("duck_held")), "o botão errado não faz nada")
				await _leave_button(walk)
			var kind := "duck" if need == "duck" else "jump"
			var lesson: Dictionary = lessons.filter(func(l: Dictionary) -> bool: return bool(l.stop))[stops - 1]
			guided_until = float(lesson.until_x) + 60.0
			# Toque curto: o SOLTAR só chega ao motor depois de `until_x`, então a vez guiada não dá para errar.
			if need == "tap":
				var pads: Array = [walk.get("_pad_jump"), walk.get("_pad_duck")]
				check(pads.all(func(c: Control) -> bool: return c.modulate.r < 0.8), "parada de toque: os dois botões apagados")
				check((walk.find_child("TutorialMore", true, false) as Control).is_visible_in_tree(), "o balão diz Toque para seguir")
				await _click(panel)
				step(walk)
			else:
				_touch(walk, kind, true)
				step(walk)
				_touch(walk, kind, false)
			check(str(walk.get("state")) == "walk", "o botão certo faz o mundo andar (parada %d, %s)" % [stops, need])
			if need in ["hold", "jump", "duck", "double"] and run.x < float(lesson.until_x) - 5.0:
				check(bool(run.get("duck_held" if kind == "duck" else "jump_held")), "o motor segue segurando até o ponto certo")
		else:
			step(walk)  # nas vezes sozinhas ninguém toca: erra e segue
			for ev: Dictionary in run.get("out"):
				if str(ev.kind) in ["hurt", "splash"]:
					if run.x < guided_until:
						guided_hurts += 1
					var say := walk.find_child("LeashSay", true, false) as Control
					quase = quase or (say.visible and (say.find_child("Text", true, false) as Label).text == "Quase!")
	check(stops == 7 and "duck" in needs and "double" in needs and "tap" in needs, "sete paradas: %s" % [needs])
	check("Toque em Pular!" in texts and "Segure Agachar!" in texts, "textos das paradas: %s" % [texts])
	check(guided_hurts == 0, "a vez guiada nunca erra (%d)" % guided_hurts)
	check(int(run.get("hurts")) + int(run.get("splashes")) > 0, "sem tocar nas vezes sozinhas, o Tiro tropeça")
	check(quase, "errou sozinho: aparece Quase!")
	check(str(walk.get("state")) == "training_done", "errar não prende: o treino termina (%s)" % str(walk.get("state")))
	var lit: Dictionary = walk.get("_tut").get("lit")
	for dot: String in ["jump", "high", "duck", "double", "bone", "scent"]:
		check(lit.has(dot), "bolinha %s acesa" % dot)
	check(not (walk.get("_finish") as Control).visible, "no cartão final o X some")
	var button := walk.get("_tut_button") as Button
	check(button.visible and button.text == "Entrar na Praça", "botão: Entrar na Praça (%s)" % button.text)
	check((walk.get("_tut_label") as Label).text.begins_with("Chegamos na Praça!"), "texto: Chegamos na Praça!")
	for i in 90:
		walk.call("tick", DT)
	check(not bool(state.call("leash_training_done")), "só conta quando toca no botão")
	var travel: Array = []
	root.get_node("Events").world_requested.connect(func(world: String, place: String) -> void: travel.append([world, place]))
	await _click(button)
	await frames(2)
	check(travel == [["park", ""]], "o botão viaja para a Praça: %s" % [travel])
	check(bool(state.call("leash_training_done")) and int(state.get("progress").call("stat", "leash_training")) == 1, "terminou: leash_training = 1")
	for id: String in ["course_hold", "course_awning", "course_bone", "course_scent", "double", "duck"]:
		check(bool(state.call("leash_hint_seen", id)), "dica vista: " + id)
	check(int(state.get("progress").call("stat", "leash_walk")) == 0 and game() == null, "não é um passeio e a tela fechou")
	# Repetir: sem custo, sem viagem, termina em "Pronto!"/"Voltar".
	_rest()
	var again := await _open_training()
	check(again != null and bool(again.get("_training")) and not bool(again.get("_arrival")), "o treino se repete")
	if again != null:
		for i in 9000:
			if str(again.get("state")) == "training_done":
				break
			if str(again.get("state")) == "tutorial" and i % 12 == 0:
				var kind := "duck" if str(again.get("_tut_wait")) == "duck" else "jump"
				_touch(again, kind, true)
				_touch(again, kind, false)
			step(again)
		check((again.get("_tut_button") as Button).text == "Voltar", "repetido termina em Voltar")
		travel.clear()
		await _click(again.get("_tut_button") as Button)
		await frames(2)
		check(travel.is_empty() and game() == null, "Voltar só fecha")
	# Sair no meio pelo X não conta, e a próxima recomeça do início.
	_fresh()
	var leaving := await _open_training()
	check(leaving != null, "o treino abre para sair no meio")
	if leaving != null:
		check(_until_stop(leaving), "parou na primeira lição")
		await _click(leaving.get("_finish") as Control)
		await _click(leaving.find_child("ConfirmEnd", true, false) as Control)
		await frames(3)
		check(game() == null and not bool(state.call("leash_training_done")), "X e Parar: saiu sem contar")
		var fresh := await _open_training()
		check(fresh != null and float((fresh.get("run") as RefCounted).get("t")) < 1.0, "voltou: recomeça do início")
		if fresh != null:
			fresh.call("cancel")
			await frames(2)
	# O "Ir" do passo da história abre o treino.
	_fresh()
	state.get("progress").claimed_quests["park_first_walk"] = false
	var places: Script = load("res://scripts/ui/places.gd")
	places.call("open_leash", "training")
	await frames(2)
	check(game() != null and bool(game().get("_training")), "o Ir do passo abre o treino")
	if game() != null:
		game().call("cancel")
		await frames(2)


func _first_walk_calm() -> void:
	_fresh()
	state.get("progress").stats["leash_training"] = 1
	var plan: Dictionary = state.call("start_leash_walk", "park_loop")
	check(not plan.has("error"), "começa o primeiro passeio: " + str(plan.get("error", "")))
	var kinds := {}
	for event: Dictionary in plan.get("events", []):
		kinds[str(event.kind)] = true
	# A Volta na praça é um percurso de plataforma: a 1ª vez é a lista fixa e calma (só o osso dourado do toldo).
	check(plan.has("course") and plan.course.chunks.size() == db.get("leash_course").routes.park_loop.first.size(), "a 1ª vez é a lista fixa")
	for bad: String in ["scent", "scare", "story", "friend"]:
		check(not kinds.has(bad), "primeiro passeio sem %s" % bad)
	check((plan.course.powers as Array).is_empty(), "primeiro passeio sem poderes")
	check(int(plan.duration) <= 32 and int(plan.duration) >= 24, "primeiro passeio curto (%s s)" % plan.duration)
	check(float(plan.speed[0]) < float(db.get("leash_course").routes.park_loop.speed[0]), "e calmo (%s)" % [plan.speed])
	state.call("cancel_leash_walk", str(plan.id))
	# Poderes só do 3º passeio em diante.
	state.get("progress").stats["leash_walk"] = 1
	state.get("progress").claimed_quests["park_leash"] = true
	state.get("progress").claimed_quests["park_first_walk"] = true
	state.get("dog").needs["energy"] = 100.0
	var second: Dictionary = state.call("start_leash_walk", "park_loop")
	check(not second.has("error"), "2º passeio abre: %s" % str(second.get("error", "")))
	check(not (second.unlocks as Dictionary).powers, "2º passeio ainda sem poderes")
	state.call("cancel_leash_walk", str(second.id))
	state.get("progress").stats["leash_walk"] = 2
	state.get("dog").needs["energy"] = 100.0
	var third: Dictionary = state.call("start_leash_walk", "park_loop")
	check(not third.has("error"), "3º passeio abre: %s" % str(third.get("error", "")))
	check(bool((third.unlocks as Dictionary).powers), "3º passeio já tem poderes")
	state.call("cancel_leash_walk", str(third.id))


func _friend_gate() -> void:
	_fresh()
	state.get("progress").stats["leash_walk"] = 3
	state.get("progress").stats["leash_walk:park_loop"] = 3  # já passeou na Volta: o passeio é o completo
	state.get("progress").claimed_quests["park_leash"] = true
	state.get("progress").claimed_quests["park_first_walk"] = true
	state.get("progress").stats["leash_training"] = 1
	state.call("dev_add_courage", 6)
	var before: Dictionary = state.call("start_leash_walk", "park_loop")
	var has_friend := false
	for event: Dictionary in before.get("events", []):
		if str(event.kind) == "friend":
			has_friend = true
	check(not has_friend, "a Pipoca não aparece no passeio antes de ser apresentada")
	state.call("cancel_leash_walk", str(before.id))
	state.get("progress").stats["friend_met:pipoca"] = 1
	var after: Dictionary = state.call("start_leash_walk", "park_loop")
	has_friend = false
	for event: Dictionary in after.get("events", []):
		if str(event.kind) == "friend":
			has_friend = true
	check(has_friend, "depois de apresentada, a Pipoca passeia junto")
	state.call("cancel_leash_walk", str(after.id))
