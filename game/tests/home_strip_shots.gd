extends SceneTree
## Capturas da home nova, parte 1 (topo, faixa e avisos). Rodar SEM --headless, com --resolution 360x780 (todas) ou
## 438x780 (só as principais) -> build/screenshots/home_e1a_topo/<largura>x780_<nome>.png

var state: Node
var db: Node
var main: Control
var notice: Object
var hud: Object
var folder := ""
var width := 360


func _initialize() -> void:
	_run.call_deferred()


func frames(amount: int = 4) -> void:
	for i in amount:
		await process_frame


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	folder = ProjectSettings.globalize_path("res://").path_join("../build/screenshots/home_e1a_topo/")
	DirAccess.make_dir_recursive_absolute(folder)
	await frames(2)
	width = root.size.x
	state.call("reset")
	state.get("progress").seen["intro"] = true
	Motion.reduced = true
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(10)
	notice = main.get("_notice")
	hud = main.get("_hud")
	# Jogo no meio do caminho: moedas e abas abertas.
	state.call("dev_start_teething")
	state.set("coins", 320)
	state.call("_changed")
	await calm()
	await shot("tudo_pronto")
	await person("lais")
	await shot("fala_lais")
	await notice_shot("aviso", "info", "As cenouras cresceram!", db.call("item_icon", "carrot"))
	if width > 360:
		quit()
		return
	for npc: String in ["bloblo", "nina", "merchant", "artisan", "guide"]:
		await person(npc)
		await shot("fala_" + npc)
	await step_state("lais", {"label": "Dar uma refeição com ovo na fase Filhotinho", "target": 1}, "progress", 0)
	await shot("frase_comprida")
	await step_state("bloblo", {"label": "Colher cenouras na horta", "target": 4, "type": "stat", "key": "produce:carrot"}, "progress", 1)
	await shot("conta_desenhos")
	await step_state("nina", {"label": "Chegar a Destemido", "target": 48}, "progress", 22)
	await shot("conta_numero")
	await step_state("lais", {"label": "Dar comida ao Tiro", "target": 1}, "ready", 1)
	await shot("pegar")
	await step_state("bloblo", {"label": "Guardar a colheita da vovó", "target": 1}, "blocked_storage", 1)
	await shot("espaco")
	await step_state("bloblo", {"label": "Brincar de bolinha com o Tiro", "target": 3, "type": "stat", "key": "play"}, "challenge", 1)
	await shot("desafio")
	await person("lais")
	await notice_shot("aviso_erro", "error", "Falta 1 cenoura para isso")
	await notice_shot("aviso_conquista", "gold", "Receita completa!")
	await notice_shot("aviso_comprido", "info", "Pegou 5 de 8. Pilha de materiais sem espaço: o resto fica aqui.")
	for screen: StringName in [&"map", &"tasks", &"bag"]:
		main.call("show_screen", screen)
		await frames(40)
		await shot("aba_" + screen)
	notice.notify("info", "Aviso em outra aba fica embaixo")
	await frames(6)
	await shot("aba_bag_aviso")
	notice.finish_current()
	main.call("show_screen", &"pet")
	await frames(8)
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("_changed")
	await calm()
	await shot("sem_moedas")
	state.get("growth").phase = "adult"
	state.set("coins", 1280)
	state.call("_changed")
	await calm()
	await shot("adulto")
	quit()


## Fecha cartões, avisos e a bandeja antiga da linha 2 (sai com a parte dos cuidados).
func calm() -> void:
	for i in 2:
		await frames(6)
		for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
			(main.get(member) as CanvasLayer).hide()
		(main.get("_modal_queue") as Array).clear()
		(main.get("_quest_rewards") as Array).clear()
		main.set("_chapter_done", 0)
		root.get_node("Events").emit_signal("sheet_close_requested")
		while notice.queued() > 0 or notice.showing() != "":
			notice.finish_current()
	main.call("show_screen", &"pet")
	await frames(4)
	hud.set_row2_right(null)
	await frames(4)


func step() -> Button:
	return main.find_child("NextStep", true, false) as Button


## Passo montado à mão: quem pede, objetivo, estado e quanto já foi.
func step_state(npc: String, goal: Dictionary, kind: String, have: int) -> void:
	var id := ""
	for key: String in db.get("quests"):
		var quest: Dictionary = db.get("quests")[key]
		if str(quest.get("npc", "")) == npc and quest.get("kind", "") == "main":
			id = key
			break
	var node := step()
	node.set("_guide", {"state": kind, "id": id, "npc": npc, "goal": goal, "value": have, "target": int(goal.get("target", 1)),
		"shared": false, "challenge": {}})
	node.call("_sync")
	await frames(8)


func person(npc: String) -> void:
	var texts := {"lais": "Levar o Tiro até o sítio da vovó", "bloblo": "Colher cenouras na horta", "nina": "Passear junto na Praça",
		"merchant": "Vender na banca do Feirante", "artisan": "Costurar um lacinho", "guide": "Conhecer o Bosque"}
	var goal := {"label": texts[npc], "target": 1}
	if npc == "bloblo":
		goal = {"label": texts[npc], "target": 3, "type": "stat", "key": "produce:carrot"}
	await step_state(npc, goal, "progress", 1 if npc == "bloblo" else 0)


func notice_shot(shot_name: String, kind: String, text: String, icon: Texture2D = null) -> void:
	notice.notify(kind, text, icon)
	await frames(8)
	await shot(shot_name)
	notice.finish_current()
	await frames(6)


func shot(shot_name: String) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder + "%dx%d_%s.png" % [width, image.get_height(), shot_name])
	print("captura ", shot_name)
