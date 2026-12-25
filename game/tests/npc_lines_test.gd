extends SceneTree
## Linhas novas independentes, contadores fresh e retrato que sobrevive ao painel vivo.

const Talk := preload("res://tests/helpers/talk.gd")

var failures: int = 0
var state: Node


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	# Consulta das salas sem esperar a viagem; a animação tem teste próprio em world_selector_test.
	Motion.reduced = true
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	check(state.get("progress").current_line_quest("merchant") == "", "Feirante espera o capítulo 18 (Vila)")
	check(state.get("progress").current_line_quest("guide") == "", "Guia espera a trilha (capítulo 14)")
	state.call("dev_jump_to_chapter", 17)
	check(state.get("progress").current_line_quest("merchant") == "merchant_meet", "Vila abre linha do Feirante")
	check(state.get("progress").current_line_quest("guide") == "guide_open_cave", "Guia já avançou pela trilha (guide_wood/guide_pebbles são aliases dos capítulos 14)")
	state.call("note_screen_opened", "village")
	check(state.call("claim_quest", "lais_village") == "", "Visita a Vila antes da venda")
	state.call("talk_to", "merchant")
	check(state.call("claim_quest", "merchant_meet") == "", "Conhece o Feirante")
	var grandma_step: String = state.get("progress").current_line_quest("bloblo")
	state.call("dev_add_items", 10)
	check(state.call("sell", "carrot", 1, "village") == "", "Primeira venda ao Feirante")
	check(state.call("claim_quest", "merchant_first_sale") == "", "Recebe primeira venda")
	check(state.call("sell", "carrot", 5, "village") == "", "Venda real conclui o excedente")
	check(state.call("claim_quest", "merchant_surplus") == "", "Recebe etapa da venda")
	check(state.get("progress").current_line_quest("bloblo") == grandma_step, "Linha do Feirante preserva a vovó")
	var snapshot: Dictionary = state.call("to_dict").duplicate(true)
	state.call("reset")
	state.call("from_dict", snapshot)
	check(state.get("progress").current_line_quest("merchant") == "merchant_orders", "Feirante persiste")
	state.call("dev_complete_quest", "merchant_orders")
	var lines_before: Dictionary = state.get("progress").active_steps().duplicate()
	var chapter_before: int = state.get("progress").chapter_index()
	check(lines_before.get("nina", "") == "nina_petshop", "linha da Nina já avançou pela Praça (veio %s)" % lines_before.get("nina", ""))
	check(state.get("progress").current_line_quest("nina") == "nina_petshop", "linha da Nina segue estável")
	check(state.get("progress").chapter_index() == chapter_before and state.get("progress").current_line_quest("bloblo") == grandma_step, "Nina preserva capítulo e linha da vovó (marcos compartilhados podem sincronizar)")
	# O Guia só aparece depois de completar o capítulo 4 (inclui agora o baú da Nina).
	state.call("dev_jump_to_chapter", 17)
	var merchant_step: String = state.get("progress").current_line_quest("merchant")
	state.call("dev_grant_upgrade", "forest_open")
	state.set("unlimited_storage", true)  # este teste mede linhas, não a pilha de materiais
	check(state.call("start_next_gathering", "trees", "lane") == "", "Guia permite coleta real")
	check(state.call("quest_error", "guide_wood") != "", "Iniciar não conclui coleta")
	state.call("dev_finish_timers")
	state.call("collect_gathering", "trees", 0)
	check(state.call("claim_quest", "guide_wood") != "", "guide_wood já foi entregue pelo alias da trilha: sem segunda entrega")
	check(state.get("progress").current_line_quest("merchant") == merchant_step, "Guia preserva o Feirante")
	snapshot = state.call("to_dict").duplicate(true)
	state.call("from_dict", snapshot)
	check(state.get("progress").current_line_quest("guide") == "guide_open_cave", "Guia persiste")
	var places_script: Script = load("res://scripts/ui/places.gd")
	check(not (places_script.call("visible_npcs", "park") as Array).has("dog_pipoca"), "Pipoca não é personagem")
	var help: Script = load("res://scripts/ui/task_help.gd")
	check(not (help.call("describe", "quest", "guide_stone") as Dictionary).get("next_target", {}).is_empty(), "Guia aponta o próximo requisito da Caverna")
	# A conversa continua a mesma enquanto o jogo muda por baixo.
	state.call("reset")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	state.update_week()
	for candidate: Dictionary in state.week_card_candidates():
		state.take_week_card(candidate)
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	var places: Script = load("res://scripts/ui/places.gd")
	places.call("open_npc", "lais")
	await create_timer(0.6).timeout
	check(Talk.current() != null, "Laís conversa")
	var portrait: TextureRect = Talk.current().find_child("Person", true, false)
	check(portrait.visible and portrait.texture.resource_path.contains("person_lais"), "Laís usa o desenho grande da tela de Missões")
	await _shot("npc_lais_request")
	var before := str(Talk.content().key)
	state.call("dev_complete_quest", "lais_feed")  # o passo completa sozinho enquanto se conversa
	await create_timer(0.8).timeout
	check(Talk.current() != null and portrait.visible and portrait.texture.resource_path.contains("person_lais"), "Receber mantém a Laís no meio")
	check(str(Talk.content().key) != before, "e a conversa segue para o próximo assunto (%s)" % str(Talk.content().key))
	await _shot("npc_lais_complete")
	check(portrait.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "Retrato ilustrado desenhado suave")
	Talk.close()
	state.call("dev_jump_to_chapter", 17)
	await create_timer(0.2).timeout
	main.get_node("Celebration").hide()
	main.call("_on_world_requested", "village", "npc:merchant")
	await create_timer(1.2).timeout
	await _shot("npc_merchant_line")
	main.call("_on_world_requested", "nature", "npc:guide")
	await create_timer(1.2).timeout
	await _shot("npc_guide_line")
	print("NPC LINES TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)


func _shot(filename: String) -> void:
	if "--screenshots" not in OS.get_cmdline_user_args():
		return
	await process_frame
	await process_frame
	var folder: String = ProjectSettings.globalize_path("res://../build/screenshots")
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder.path_join(filename + ".png"))
