extends SceneTree
## Joga do zero até o Filhotinho só com toques de verdade, fazendo o que o guia e a faixa do topo pedem: confere que a
## história não trava com o guia ligado e tira uma foto de cada passo. Fora da suíte (leva uns 2 minutos).
## Confere também que o guia nunca escurece a tela, nunca tem "Pular" nem "Entendi", fala num lugar só, não deixa fala presa
## na faixa, não pede a lista de mundos e mostra a mãozinha em todo passo com gesto (por isso espera por ela antes de tocar).
## E que é uma coisa de cada vez: com o Tiro no meio de um cuidado (comer, banho, bolinha) nada novo aparece (`HomePace`).
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/home_first_day_walk.gd -- --out=home_primeiro_dia
## Com --headless anda igual, sem fotos. Sai com 1 (TRAVOU) se ficar parado `STUCK` segundos no mesmo ponto.
## Não grava o save pessoal.

const Bot := preload("res://tests/helpers/cook_play_bot.gd")
const STUCK := 16.0
## Era 170: agora o dedo espera a mãozinha voltar (2,4 s depois de soltar) antes de cada gesto.
## E o começo espera ele terminar cada cuidado.
const LIMIT := 250.0
## A mãozinha volta em 2,4 s; passou disto, ela não apareceu.
const HAND_WAIT := 3.6
## Voltar tantas vezes à mesma situação também é travar (ex.: um toque que leva para outra aba).
const REPEAT := 5
## Botões que fecham ou seguem um cartão grande, na ordem de preferência.
const CARD_BUTTONS := ["CloseCeremony", "Primary"]
## Botões de folha (compra, conversa) quando o guia não está apontando para nada.
const SHEET_BUTTONS := ["BuildUpgrade", "BalloonMore", "BalloonGo", "GrowButton"]

var state: Node
var main: Control
var folder := ""
var started := 0.0
var touches := 0
var shots := 0
var last_signature := ""
var last_change := 0.0
var visits: Dictionary = {}
var log_lines: Array[String] = []
var notices: Array[String] = []
var problems: Dictionary = {}  # o que o guia fez de errado -> onde
var _stray := 0.0
var read := 0.0  # quanto a pessoa demora lendo cada fala de uma página (o filme usa 2 s)

var _calm: Array[String] = []  # o que já estava à vista quando ele começou a curtir o cuidado
var _curtindo := false


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	Engine.max_fps = 60
	Input.use_accumulated_input = false
	_run.call_deferred()
	create_timer(LIMIT + 20.0).timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		quit(1))


func clock() -> float:
	return Time.get_ticks_msec() / 1000.0


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func say(text: String) -> void:
	var line := "%6.1f s  %-16s %s" % [clock() - started, quest(), text]
	log_lines.append(line)
	print(line)


func quest() -> String:
	return str(state.get("progress").call("current_main_quest"))


func node(node_name: String) -> Control:
	return main.find_child(node_name, true, false) as Control


func seen(node_name: String) -> Control:
	for found: Node in main.find_children(node_name, "Control", true, false):
		var control := found as Control
		if control.is_visible_in_tree() and not control.is_queued_for_deletion() and control.modulate.a > 0.2:
			return control
	return null


# --- Dedo ----------------------------------------------------------------------------------------

func to_window(at: Vector2) -> Vector2:
	return root.get_final_transform() * at


func press(at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = to_window(at)
	event.pressed = down
	Input.parse_input_event(event)
	if down:
		touches += 1


func slide(from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = to_window(to)
	event.relative = to_window(to) - to_window(from)
	Input.parse_input_event(event)


func tap(at: Vector2) -> void:
	press(at, true)
	await wait(0.07)
	press(at, false)


func tap_node(control: Control) -> void:
	await tap(control.get_global_rect().get_center())


## Arrasta por uma lista de pontos, `speed` pixels por segundo.
func drag(points: Array[Vector2], speed: float = 700.0) -> void:
	var at := points[0]
	press(at, true)
	await process_frame
	for i in range(1, points.size()):
		var goal := points[i]
		while at.distance_to(goal) > 0.5:
			var next := at.move_toward(goal, speed / 60.0)
			slide(at, next)
			at = next
			await process_frame
	await process_frame
	press(at, false)


# --- Jogador -------------------------------------------------------------------------------------

func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", str(load("res://scripts/util/build_info.gd").call("data_dir")) + "home_primeiro_dia_descartavel.json")
	state = root.get_node("GameState")
	state.call("reset")
	var events := root.get_node("Events")
	events.toast_requested.connect(func(text: String) -> void: notices.append("%s: %s" % [quest(), text]))
	events.notice_requested.connect(func(kind: String, text: String, _item: String) -> void: notices.append("%s: [%s] %s" % [quest(), kind, text]))
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(360, 780)
	started = clock()
	last_change = started
	await wait(1.0)
	node("PetScreen").set("preview_hour", 12)
	process_frame.connect(_watch_calm)
	while clock() - started < LIMIT:
		var signature := _signature()
		if signature != last_signature:
			last_signature = signature
			last_change = clock()
			say("· " + signature)
			await _shot()
			visits[signature] = int(visits.get(signature, 0)) + 1
			if int(visits[signature]) > REPEAT:
				await _shot("TRAVOU")
				_finish("TRAVOU girando em " + signature)
				return
		elif clock() - last_change > STUCK:
			await _shot("TRAVOU")
			_finish("TRAVOU em " + signature)
			return
		_check_guide()
		if _arrived():
			await wait(1.0)
			await _shot("fim")
			_finish("")
			return
		var did := await _act()
		if did != "":
			say("  " + did)
		await wait(0.35 if did != "" else 0.12)
	_finish("passou do tempo")


## Virou Filhotinho, sem nada aberto e já no passo seguinte da história.
func _arrived() -> bool:
	return int(state.get("growth").call("phase_index")) >= 1 and not bool(main.call("story_card_pending")) and quest() not in ["growth_1_puppy", "lais_growth"] and (state.get("progress").seen as Dictionary).has("ui:growth_list")


func _signature() -> String:
	var guide := node("WeekTutorial")
	var lesson := ""
	if guide != null and guide.is_visible_in_tree():
		lesson = "%s:%d" % [guide.get("active"), int(guide.get("step"))]
	var food := node("LessonGuide")
	if food != null and food.is_visible_in_tree():
		lesson = "aula %s:%d" % [food.get("kind"), int(food.get("beat"))]
	var game := main.get_node_or_null("CookTogether")
	if game != null:
		lesson = "cozinha %s" % game.get("phase")
	var talk := _page_talk()
	if talk != null:
		lesson = "conversa %s:%d" % [talk.get_parent().get("lesson"), int(talk.get("index"))]
	return "%s | %s | %s%s" % [quest(), lesson, main.get("_current_screen"), " | cartão" if bool(main.call("_card_open")) else ""]


## A conversa que uma página inteira está contando (crescimento ou dia e noite), se houver.
func _page_talk() -> Control:
	var talk := node("PageTalk")
	return talk if talk != null and not talk.is_queued_for_deletion() and bool(talk.call("running")) else null


func _act() -> String:
	var talk := _page_talk()
	if talk != null:
		if not bool(talk.call("ready_for_tap")):
			return ""
		var wanted: Rect2 = talk.call("target_rect")
		if wanted.has_area():
			await _await_page_hand(talk)
		await wait(read)
		await tap(wanted.get_center() if wanted.has_area() else root.get_visible_rect().size * Vector2(0.5, 0.45))
		return "toca na conversa"
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		return await _act_intro(intro as Node)
	var game := main.get_node_or_null("CookTogether")
	if game != null:
		return await _act_cook(game)
	if bool(main.call("_card_open")):
		for button_name: String in CARD_BUTTONS:
			var button := seen(button_name)
			if button != null:
				await tap_node(button)
				return "toca em " + button_name
		return ""
	var lesson := node("LessonGuide")
	if lesson != null and lesson.is_visible_in_tree():
		if str(lesson.get("kind")) == "food" and int(lesson.get("beat")) == 1:
			await _await_hand(lesson)
			return await _feed(lesson.get("_target"))
		await _await_hand(lesson)
		await tap((lesson.get("_target") as Rect2).get_center())
		return "toca nas tigelas"
	var guide := node("WeekTutorial")
	if guide != null and guide.is_visible_in_tree() and str(guide.get("active")) != "":
		return await _act_guide(guide)
	for button_name: String in SHEET_BUTTONS:
		var button := seen(button_name)
		if button != null:
			await tap_node(button)
			return "toca em " + button_name
	if state.get("plots").any(func(plot: Dictionary) -> bool: return str(plot.get("crop", "")) != "" and float(plot.ready_at) > float(state.call("now"))):
		await wait(1.2)
		state.call("dev_finish_timers")
		return "(horta: tempo adiantado)"
	# O prêmio se pega onde a pessoa estiver: a faixa vale no Mapa também.
	if quest() == "lais_first_crops" and str(main.get("_current_screen")) == "map" and seen("StepClaim") == null:
		return await _farm_alone()
	# Painel de consulta aberto (ex.: "Hoje") sem guia pedindo nada: fecha no X.
	var panel := main.find_child("TodayScreen", true, false)
	if panel != null:
		var close := panel.find_child("CloseButton", true, false) as Control
		if close != null:
			await tap_node(close)
			return "fecha o painel"
	if int(main.get("_hud").next_step.get("_air")) > 0:
		return ""  # o cesto ainda está levando a colheita para quem pediu
	for button_name: String in ["StepOpen", "StepClaim", "StepGive", "StepGo"]:
		var button := seen(button_name)
		if button != null:
			await tap_node(button)
			return "toca na faixa: " + button_name
	# Parado noutra aba, sem guia: volta ao Tiro, onde a faixa diz o próximo passo.
	if str(main.get("_current_screen")) != "pet" and clock() - last_change > 4.0 and main.find_child("CookPanel", true, false) == null:
		await tap_node(node("PetTab"))
		await wait(0.6)
		return "sem nada pedindo: volta ao Tiro"
	return ""


## No Sítio sem o guia (a lição da horta acaba na primeira colheita): colhe o que está pronto e planta a batata.
func _farm_alone() -> String:
	var room := node("World_farm")
	if room == null or not room.is_visible_in_tree():
		return ""
	var ready: Rect2 = room.call("week_tutorial_rect", "harvest")
	if ready.has_area():
		await tap(ready.get_center())
		await wait(0.4)
		return "colhe sozinho"
	var plot: Rect2 = room.call("week_tutorial_rect", "plot")
	if not plot.has_area():
		return ""
	var seed_tile := seen("Tile_potato")
	if seed_tile == null:
		await tap(plot.get_center())
		await wait(0.5)
		return "toca num canteiro vazio"
	var from := seed_tile.get_global_rect().get_center()
	var goal := plot.get_center() + Vector2(0, 40)
	await drag([from, from.lerp(goal, 0.5), goal, goal + Vector2(10, 4), goal], 520.0)
	return "planta a batata"


func _act_intro(intro: Node) -> String:
	match int(intro.get("state")):
		0:  # caixa fechada
			var box := seen("ArrivalBox")
			if box == null:
				return ""
			await tap_node(box)
			await wait(1.0)
			return "toca na caixinha"
		2:  # carinho: vai e vem na cabecinha até ele sair
			var head := seen("ArrivalHead")
			if head == null:
				return ""
			var at := head.get_global_rect().get_center()
			var points: Array[Vector2] = [at]
			for i in 8:
				points.append(at + Vector2(44 if i % 2 == 0 else -44, 0))
			await drag(points, 520.0)
			return "carinho na cabeça"
		_:  # abrindo ou saindo: é só olhar
			return ""


func _act_cook(game: Node) -> String:
	if not (game.get("robot") as Callable).is_valid():
		Engine.time_scale = 3.0  # a partida inteira leva quase um minuto; aqui ela só precisa terminar
		var brain: RefCounted = Bot.brain(2, 7)
		game.set("robot", func(run: RefCounted, dt: float) -> void: brain.call("tick", run, dt))
		return "cozinha junto (robô)"
	for button_name: String in ["GiveToTiro", "CookStart"]:
		var button := seen(button_name)
		if button != null:
			Engine.time_scale = 1.0
			await tap_node(button)
			return "toca em " + button_name
	return ""


func _pet() -> Control:
	return node("PetScreen")


## Da roda de comidas até a boca.
func _feed(from: Rect2) -> String:
	var mouth: Vector2 = (_pet().call("head_rect") as Rect2).get_center()
	await drag([from.get_center(), from.get_center().lerp(mouth, 0.5), mouth], 620.0)
	await wait(0.6)
	return "arrasta a comida até ele"


func _act_guide(guide: Control) -> String:
	if bool(guide.call("_reading")):
		return ""  # fala de leitura: segue sozinha
	await _expect_hand(guide)
	if not guide.is_visible_in_tree():
		return ""
	var lesson: Dictionary = guide.get("_shown")
	var steps: Array = lesson.get("steps", [])
	var target: Rect2 = guide.get("_anchor_rect")
	if not target.has_area():
		return ""
	var center := target.get_center()
	var gesture := str((steps[int(guide.get("step"))] as Dictionary).get("gesture", "tap")) if not steps.is_empty() else "tap"
	match gesture:
		"feed":
			return await _feed(target)
		"scrub":
			var back: Vector2 = (_pet().call("back_rect") as Rect2).get_center()
			var points: Array[Vector2] = [center, back]
			for i in 14:
				points.append(back + Vector2(40 if i % 2 == 0 else -40, (i % 3) * 6 - 6))
			await drag(points, 900.0)
			return "esfrega a esponja"
		"throw":
			var goal := Vector2(root.get_visible_rect().size.x * 0.5 + 106.0, float(_pet().call("head_top")) + 120.0)
			await drag([center, center.lerp(goal, 0.2), goal], 1500.0)
			await wait(0.5)
			return "joga a bolinha"
		"plot":
			var plot: Rect2 = guide.call("_target", "@plot", true)
			if not plot.has_area():
				return ""
			var goal := plot.get_center() + Vector2(0, 40)
			await drag([center, center.lerp(goal, 0.5), goal, goal + Vector2(10, 4), goal], 520.0)
			return "leva a semente ao canteiro"
	await tap(center)
	return "toca em %s (%s) %s" % [guide.get("_anchor_name"), lesson.get("id", ""), Rect2i(target)]


# --- O que o guia mostra -----------------------------------------------------------------------

func _fault(what: String) -> void:
	if not problems.has(what):
		problems[what] = _signature()
		say("PROBLEMA: " + what)


func _await_hand(guide: Control) -> void:
	var hand: Control = guide.get("_hand")
	var until := clock() + HAND_WAIT
	while clock() < until and guide.is_visible_in_tree() and not hand.visible:
		await process_frame
	if guide.is_visible_in_tree() and not hand.visible:
		_fault("sem mãozinha em " + _signature())


## Todo passo mostra a mãozinha, menos a fala de leitura de um passo e o cartão do desejo aberto.
func _expect_hand(guide: Control) -> void:
	var lesson: Dictionary = guide.get("_shown")
	var index := int(guide.get("step"))
	var reading: bool = lesson.has("steps") and str(lesson.steps[index].get("advance", "")) == "tap" and str(lesson.get("format", "")) != "balloon"
	if not reading and not (str(guide.get("active")) == "wish" and index == 1):
		await _await_hand(guide)


func _await_page_hand(talk: Control) -> void:
	var until := clock() + HAND_WAIT
	var hand: Control = talk.get("_hand")
	while clock() < until and is_instance_valid(hand) and not hand.visible:
		await process_frame
	if is_instance_valid(hand) and not hand.visible:
		_fault("sem mãozinha em " + _signature())


func _muted(guide: Node) -> bool:
	var shown: Dictionary = guide.get("_shown")
	return shown.has("steps") and bool(shown.steps[int(guide.get("step"))].get("mute", false))


func _check_guide() -> void:
	for veil: Node in main.find_children("Veil_*", "ColorRect", true, false):
		if (veil as ColorRect).is_visible_in_tree() and (veil as ColorRect).color.a > 0.01:
			_fault("o véu apareceu")
	for button_name: String in ["TutorialSkip", "LessonSkip", "TutorialAccept", "LessonNext", "VoiceNext"]:
		if seen(button_name) != null:
			_fault("Pular ou Entendi à vista: " + button_name)
	if bool(node("WorldsScreen").call("is_map_open")):
		_fault("a lista de mundos abriu")
	var strip: Control = main.get("_hud").next_step
	var voice: Dictionary = strip.get("_voice")
	var talking := false
	for guide_name: String in ["WeekTutorial", "LessonGuide"]:
		var guide := node(guide_name)
		if guide == null or not guide.is_visible_in_tree():
			continue
		talking = true
		if guide_name == "WeekTutorial" and _muted(guide):
			continue  # passo só com a mãozinha: o próprio botão já diz o que é
		var balloon: Control = guide.get("_hint")
		# Falou o bastante e a faixa voltou ao pedido: só a mãozinha continua.
		if voice.is_empty() and not balloon.visible and guide_name == "WeekTutorial" and float(guide.get("_spoken")) >= 9.0:
			continue
		if balloon.visible != voice.is_empty():
			_fault("a frase não está em um lugar só (faixa %s, balãozinho %s)" % [not voice.is_empty(), balloon.visible])
	var intro: Variant = main.get("_intro")
	# A chegada fala na faixa por conta própria; fora dela, faixa com voz e sem lição é fala presa.
	# (na caixinha do capítulo quem fala é a dança dos prêmios)
	_stray = 0.0 if talking or voice.is_empty() or is_instance_valid(intro) or bool(strip.get("dancing")) else _stray + 1.0
	if _stray > 3.0:
		_fault("fala presa na faixa: " + str(voice.get("text", "")))
	var face := node("HudAvatar")
	var waits: bool = load("res://scripts/ui/home_pace.gd").call("star_waits")  # ele ainda está comendo: a estrela vem depois
	if face.visible != (state.get("progress").call("stat", "feed") > 0 or int(state.get("growth").call("phase_index")) > 0) and not waits:
		_fault("o rostinho aparece na hora errada")


## Uma coisa de cada vez: enquanto ele curte um cuidado, nada novo entra na tela.
func _watch_calm() -> void:
	if not is_instance_valid(main) or not node("PetScreen").is_visible_in_tree():
		_curtindo = false
		return
	var busy: bool = load("res://scripts/ui/home_pace.gd").call("first_days") and float(node("PetScreen").get("_animator").call("care_left")) > 0.0
	if not busy:
		_curtindo = false
		return
	var now := _on_screen()
	if not _curtindo:
		_curtindo = true
		_calm = now
		return
	for item in now:
		if item not in _calm:
			_calm.append(item)
			_fault("apareceu com ele no meio do cuidado: " + item)


func _on_screen() -> Array[String]:
	var found: Array[String] = []
	for piece_name: String in ["Care_sponge", "Care_ball", "SleepButton", "MapTab", "TasksTab", "BagTab", "ManualButton", "AlbumButton"]:
		var piece := node(piece_name)
		if piece != null and piece.is_visible_in_tree() and not (piece_name.ends_with("Tab") and bool(main.call("tabs_hidden"))):
			found.append(piece_name)
	for guide_name: String in ["WeekTutorial", "LessonGuide"]:
		var guide := node(guide_name)
		if guide != null and guide.is_visible_in_tree() and str(guide.get("active")) != "":
			found.append("%s %s" % [guide_name, guide.get("active")])
	var strip: Control = main.get("_hud").next_step
	if seen("StepClaim") != null:
		found.append("prêmio na faixa")
	if not (strip.get("_voice") as Dictionary).is_empty():
		found.append("fala da faixa: " + str(strip.get("_voice").get("text", "")))
	return found


# --- Fotos e fim ---------------------------------------------------------------------------------

func _shot(tag: String = "") -> void:
	if folder == "":
		return
	await wait(0.55)
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	shots += 1
	var lesson := last_signature.replace(" | ", "__").replace(":", "").replace(" ", "")
	root.get_texture().get_image().save_png(path + "%02d_%s.png" % [shots, tag if tag != "" else lesson])


func _finish(problem: String) -> void:
	print("AVISOS NA TELA (%d):" % notices.size())
	for line: String in notices:
		print("   ", line)
	for what: String in problems:
		print("GUIA: ", what, "  [", problems[what], "]")
	if problem == "" and not problems.is_empty():
		problem = "%d problema(s) no guia" % problems.size()
	print("PRIMEIRO DIA: %s · %d toques · %.0f s · %d fotos" % ["OK" if problem == "" else "FAIL " + problem, touches, clock() - started, shots])
	quit(0 if problem == "" else 1)
