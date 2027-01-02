extends SceneTree
## Capturas da tela do Tiro em cada etapa do jogo (da caixinha ao adulto), com o guia de verdade ligado, e a conta de
## quantas peças pedem atenção ao mesmo tempo. NÃO é teste. Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/home_stages_shots.gd -- --out=home_etapas [--only=a,b]
## PNGs em build/screenshots/<out>/<largura>_<caso>.png e a conta em <out>/pedidos.txt. Não grava o save pessoal.

## Peças que chamam o jogador (nome do nó → o que ela pede).
const ASKS := {
	"AvatarAsk": "selo no retrato", "MealDay": "sol/lua no retrato", "GrowthReadyAlert": "Pode Crescer!",
	"NextStep": "cartão do próximo passo", "StepClaim": "botão Pegar", "GrowBubble": "balão Crescer",
	"MealBubble": "balão da comidinha", "NeedBubble": "balão do cuidado", "WishBubble": "balão do desejo",
	"MoodBubble": "fala do Tiro", "GiveGift": "botão Dar",
	"NotebookNewBadge": "selo do caderninho", "AlbumNewBadge": "selo do Álbum", "CollectWalk": "achados do passeio", "VisitBubble": "amigo em visita",
	"NpcMapBadge": "selo do Mapa", "PetNewDot": "ponto na aba Tiro", "BagGiftDot": "ponto na Mochila", "TopNotice": "aviso",
	"TutorialHand": "mão do guia", "TutorialBalloon": "balão do guia", "WeekTutorialHint": "dica do guia",
}

var state: Node
var main: Control
var folder := "res://../build/screenshots/home_etapas/"
var only: PackedStringArray = []
var lines: Array[String] = []


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	_run.call_deferred()
	create_timer(170).timeout.connect(func() -> void: quit(1))


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func node(node_name: String) -> Control:
	return main.find_child(node_name, true, false) as Control


func wants(tag: String) -> bool:
	return only.is_empty() or tag in only


func clear_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var modal: Variant = main.get(member)
		if modal is CanvasLayer:
			(modal as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


func count_asks() -> Array[String]:
	var found: Array[String] = []
	for id: String in ASKS:
		var control := node(id)
		if control == null or not control.is_visible_in_tree() or control.modulate.a < 0.1:
			continue
		if id == "MealDay" and str(control.get_meta("state", "")) != "asking":
			continue
		found.append(str(ASKS[id]))
	return found


func shot(tag: String, seconds: float = 0.8) -> void:
	if not wants(tag):
		return
	await wait(seconds)
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "%d_%s.png" % [image.get_width(), tag])
	var asks := count_asks()
	var line := "%s: %d  %s" % [tag, asks.size(), ", ".join(asks)]
	lines.append(line)
	print(line)


func claim(id: String) -> void:
	state.call("claim_quest", id)
	await wait(0.3)
	clear_modals()


## Passa as falas em que o guia só explica, para a captura mostrar o passo em que a pessoa faz alguma coisa.
func accept_lesson() -> void:
	for turn: int in 3:
		var guide := node("WeekTutorial")
		if guide == null or not guide.visible or not bool(guide.call("_reading")):
			return
		await load("res://tests/helpers/strip_player.gd").leu(self, guide)
		await wait(0.5)


func pet() -> void:
	main.call("show_screen", &"pet")
	clear_modals()
	await wait(0.3)


func set_needs(values: Dictionary) -> void:
	for id: String in values:
		state.call("dev_set_need", id, float(values[id]))


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", str(load("res://scripts/util/build_info.gd").call("data_dir")) + "home_etapas_descartavel.json")
	state = root.get_node("GameState")
	state.call("reset")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(1.2)
	node("PetScreen").set("preview_hour", 12)
	(main.get("_hud").get("dev_button") as Control).visible = false
	await _act_one()
	await _week()
	await _later()
	await _return()
	var out := FileAccess.open(ProjectSettings.globalize_path(folder) + "pedidos.txt", FileAccess.WRITE)
	if out != null:
		out.store_string("\n".join(lines) + "\n")
	quit(0)


## Capítulo 1: a caixinha e um cuidado por vez, com o guia.
func _act_one() -> void:
	var intro: Node = main.get("_intro")
	if intro != null:
		intro.call("_finish")
		await wait(0.9)
	await pet()
	await shot("01_tour", 0.8)
	state.call("finish_home_tour")
	await claim("welcome")
	await wait(0.9)
	await accept_lesson()
	await shot("02_comida_guia", 1.0)
	var tray := node("CareTray")
	await shot("03_um_botao", 0.9)
	tray.call("open_food_menu")
	await shot("04_dar_papinha", 0.9)
	tray.call("close_food_menu")
	state.call("feed", "puppy_mash")
	await claim("lais_feed")
	state.call("bathe")
	await claim("lais_bath")
	state.call("play")
	await claim("lais_play")
	state.call("buy_upgrade", "dog_bed")
	await claim("lais_bed")
	await pet()
	await shot("05_fim_da_casa", 0.9)


## Capítulos 2 a 11: a rotina do dia, com e sem pedidos.
func _week() -> void:
	state.call("dev_start_teething")
	state.call("dev_content_day", 3)
	(node("WeekTutorial") as Control).set_process(false)
	(node("WeekTutorial") as Control).hide()
	await pet()
	set_needs({"hunger": 90.0, "happiness": 90.0, "energy": 90.0, "hygiene": 90.0})
	await shot("06_calmo", 4.0)
	state.call("dev_next_period")
	set_needs({"happiness": 30.0, "hygiene": 25.0, "energy": 60.0})
	state.call("dev_refresh_wishes")
	await pet()
	await shot("07_tudo_pedindo", 1.0)
	await shot("08_fileira", 0.9)
	node("CareTray").call("open_food_menu")
	await shot("10_comidas", 0.9)
	node("CareTray").call("close_food_menu")
	await _puppy_gift()


## Filhotinho com o mordedor na mão (só falta ele para crescer), duas fotos e, depois, dormindo à noite.
func _puppy_gift() -> void:
	state.call("dev_start_teething")
	(node("WeekTutorial") as Control).set_process(false)
	(node("WeekTutorial") as Control).hide()
	var growth: Object = state.get("growth")
	(growth.get("delivered") as Dictionary).get("teething", {}).erase("chew_ring")
	(growth.get("done") as Dictionary).get("teething", {}).erase("key")
	(state.get("inventory") as Object).call("add", "chew_ring", 1)
	for id: String in ["h_arrival", "f_bath"]:
		state.call("dev_take_photo", id, 1)
	state.call("dev_fill_needs")
	await pet()
	await shot("16_mordedor", 1.4)
	node("PetScreen").set("preview_hour", 21)
	state.get("dog").set("sleeping", true)
	state.call("_changed")
	await pet()
	await shot("17_filhote_dormindo", 4.5)
	state.get("dog").set("sleeping", false)
	node("PetScreen").set("preview_hour", 12)


## A volta ao jogo: o presente do dia na faixa, o Bom dia do dia 2 e quem cresceu dormindo.
func _return() -> void:
	state.call("dev_start_teething")
	(node("WeekTutorial") as Control).set_process(false)
	(node("WeekTutorial") as Control).hide()
	node("PetScreen").set("preview_hour", 9)
	state.call("dev_set_phase", "puppy")
	state.call("dev_week_goto", 2)
	state.call("dev_week_hour", 9)
	state.call("update_week")
	var notice: Object = main.get("_notice")
	var calm := func() -> void:
		state.call("take_prizes")
		state.call("open_chapter_box")
		state.get("news").clear()
		while notice.call("queued") > 0 or notice.call("showing") != "":
			notice.call("finish_current")
		node("MoodBubble").hide()
	await pet()
	await wait(1.0)
	calm.call()
	state.get("progress").daily_gift = {"period": "", "count": 1}
	main.call("_maybe_welcome", 3600.0)
	await shot("26_voltou_presente", 1.6)
	calm.call()
	state.get("week").routine = {}
	state.get("progress").seen.erase("week_morning:2")
	state.get("economy").granted["week_morning:2"] = true
	state.call("_changed")
	await shot("27_bom_dia_dia2", 1.4)
	calm.call()
	state.call("dev_set_phase", "explorer")
	state.call("dev_complete_growth_reqs")
	state.get("dog").needs["energy"] = 20.0
	state.call("set_sleeping", true)
	node("PetScreen").set("preview_hour", 21)
	await pet()
	calm.call()
	state.call("grow")
	await shot("28_cresceu_dormindo", 1.8)


## Só o desejo no balão: sem presente para dar, sem comida do dia pendente e bem cuidado.
func wish(id: String) -> void:
	state.get("inventory").counts.erase("first_leash")
	state.call("dev_fill_needs")
	if str(node("PetScreen").call("_wanted").kind) == "meal":
		state.get("inventory").add("puppy_mash", 1)
		state.call("feed", "puppy_mash")
	state.get("prizes").reset()
	state.get("news").clear()
	var key := str(state.call("wish_def", id).goal.key)
	state.get("wishes").current = {"id": id, "item": "", "period": state.call("moment_period"), "progress": state.get("progress").stat(key), "since": state.call("now")}
	state.call("_changed")
	await pet()
	for _i in 40:  # ele termina de comer: os botões voltam
		clear_modals()
		if node("CareRow").is_visible_in_tree() and node("CareRow").modulate.a > 0.95: break
		await wait(0.25)
	await wait(1.0)
	node("MoodBubble").hide()


## O desejo sem cartão: a mãozinha do carinho, o passeio com "Ir" e a janelinha do Brincar.
func _wishes() -> void:
	if wants("19_desejo_carinho"):
		await wish("pet")
		node("PetScreen").call("_answer_wish")
		await shot("19_desejo_carinho", 1.3)
		node("CareTray").call("clear_pointer")
	if wants("20_desejo_passeio"):
		await wish("walk")
		await shot("20_desejo_passeio", 1.4)
	if wants("21_brincar"):
		await wish("play")
		node("CareTray").call("choose_care", "ball")
		await shot("21_brincar", 0.8)
		node("CareTray").call("cancel")
	state.get("wishes").current = {}
	state.get("inventory").add("first_leash", 1)
	await pet()


## Dentinhos em diante: presente, foto na parede, passeio, sono e as outras fases.
func _later() -> void:
	state.call("dev_start_praca")
	(node("WeekTutorial") as Control).set_process(false)
	(node("WeekTutorial") as Control).hide()
	for id: String in ["h_arrival", "f_bath", "h_growth_puppy"]:
		state.call("dev_take_photo", id, 3)
	set_needs({"happiness": 30.0, "hygiene": 25.0})
	state.call("dev_next_period")
	state.call("dev_refresh_wishes")
	await pet()
	await shot("11_dentinhos_presente", 1.2)
	# A coleira por dar, com o guia ligado: na aba Missões a lição não pode cobrir os pedidos com texto.
	if wants("18_missoes_coleira"):
		state.get("prizes").reset()
		state.get("news").clear()
		(node("WeekTutorial") as Control).set_process(true)
		main.call("show_screen", &"tasks")
		for _i in 7:  # prêmios do dia e cartões do pulo no tempo não interessam aqui
			clear_modals()
			load("res://tests/helpers/strip_player.gd").calma(state)
			await wait(0.5)
		for page: Node in main.find_children("*", "Control", true, false):
			if page.has_method("show_person"):
				page.call("show_person", "lais")
		await shot("18_missoes_coleira", 2.5)
		(node("WeekTutorial") as Control).set_process(false)
		(node("WeekTutorial") as Control).hide()
		await pet()
	await _wishes()
	state.get("dog").set("sleeping", true)
	state.call("_changed")
	await shot("12_dormindo", 1.2)
	state.get("dog").set("sleeping", false)
	state.call("dev_fill_needs")
	node("PetScreen").set("preview_hour", 21)
	node("PetScreen").call("_refresh")
	await shot("13_noite", 1.0)
	node("PetScreen").set("preview_hour", 12)
	for phase: String in ["explorer", "young", "adult"]:
		state.call("dev_set_phase", phase)
		await pet()
		await shot("14_" + phase, 0.7)
	state.call("dev_unlock_everything")
	state.call("dev_fill_needs")
	var refused := str(state.call("start_walk", "park_loop"))
	if refused != "":
		push_error("HOME_STAGES: o passeio não começou: " + refused)
	await pet()
	await shot("15_passeando", 1.0)
	await _back()


## Ele volta sozinho: o aviso para quem está no Sítio, o balão "Ver" e, depois, o amigo que veio visitar.
func _back() -> void:
	main.call("_on_world_requested", "farm", "")
	await wait(4.0)
	clear_modals()
	var notice: Node = main.get("_notice")  # os degraus de coragem do atalho não interessam aqui
	(notice.get("_queue") as Array).clear()
	notice.call("finish_current")
	await wait(0.6)
	state.get("walk_state").current["ready_at"] = float(state.call("now")) - 1.0
	state.call("return_due_walk")
	(notice.get("_queue") as Array).assign((notice.get("_queue") as Array).filter(func(entry: Dictionary) -> bool: return "voltou" in str(entry.text)))
	await shot("22_voltou_sitio", 1.4)
	await pet()
	node("MoodBubble").hide()
	await shot("23_voltou", 1.6)
	state.call("mark_walk_result_shown")
	await wish("pet")
	state.get("wishes").current = {}
	var entry: Dictionary = state.get("friend_state").entry("pipoca").duplicate(true)
	entry.visit_pending = true
	entry.visit_gift = {"coins": 5, "items": {}}
	state.get("friend_state").friends["pipoca"] = entry
	state.call("_changed")
	await pet()
	node("MoodBubble").hide()
	await shot("24_visita", 1.6)
	node("PetScreen").call("_greet_guest")
	await shot("25_visita_recebida", 0.6)
