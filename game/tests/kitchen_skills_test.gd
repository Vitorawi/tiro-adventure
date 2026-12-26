extends "res://tests/kitchen_test.gd"
## As habilidades do cozinheiro dentro da cozinha: o botão ao lado do Tiro, a página com as nove medalhas, o "Ganhe" que
## leva a cozinhar, e o aviso dourado (na cozinha e na aba Tiro) quando uma habilidade nova chega. Tudo por toque real.


func _skills_on() -> bool:
	return panel() != null and bool(panel().get("skills_mode"))


## Tira da tela e da fila o que o começo do teste anunciou.
func _quiet() -> void:
	var notice: Object = main.get("_notice")
	(notice.get("_queue") as Array).clear()
	notice.call("finish_current")
	await wait(0.4)


func _scenarios() -> void:
	_fresh()
	_add({"carrot": 30, "potato": 20, "corn": 9})
	state.call("dev_chef_points", 0)
	await _open("puppy_mash")
	await wait(0.6)
	await _quiet()
	await _page()
	await _earned_in_kitchen()
	await _earned_at_home()


func _page() -> void:
	print("== botão e página")
	var button := find("SkillsButton") as Control
	check(button != null and button.is_visible_in_tree() and button.size.x >= 44.0 and button.size.y >= 44.0, "o botão das habilidades está na cozinha")
	await tap(button)
	await wait(0.7)
	check(_skills_on() and find("SkillCard").is_visible_in_tree(), "o botão abre as habilidades")
	for row: Dictionary in state.call("chef_levels"):
		var medal := find("Skill_" + str(row.skill.id)) as Control
		check(medal != null and medal.size.x >= 44.0, "medalha de %s" % row.skill.name)
	check((find("SkillName") as Label).text == "Faro de cozinha", "abre na próxima habilidade (%s)" % (find("SkillName") as Label).text)
	await tap(find("Skill_chef_hat"))
	await wait(0.4)
	check((find("SkillName") as Label).text == "Chapéu de chef", "tocar na medalha mostra a habilidade")
	await shot("a_habilidades", 0.8)
	await tap(find("Earn_new"))
	await wait(0.8)
	check(not _skills_on() and bool(panel().get("invent_mode")), "Ganhe · Inventar leva a inventar")
	panel().call("go_skills", true)
	await wait(0.5)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc)
	await wait(0.6)
	check(panel() != null and not _skills_on(), "voltar sai das habilidades sem fechar a cozinha")


func _earned_in_kitchen() -> void:
	print("== habilidade nova na cozinha")
	state.call("chef_add", 12)
	await wait(0.9)
	var banner := main.find_child("GoldNotice", true, false) as Control
	check(banner.is_visible_in_tree() and not (main.find_child("Toast", true, false) as Control).visible, "o aviso é a faixa dourada, não a pílula de texto")
	await shot("b_aviso", 0.2)
	await tap(banner.find_child("StepOpen", true, false))
	await wait(1.0)
	check(_skills_on() and (find("SkillName") as Label).text == "Faro de cozinha", "Ver abre as habilidades na que chegou")
	check(not banner.visible, "o aviso sai depois do Ver")
	panel().call("close")
	await wait(0.6)


func _earned_at_home() -> void:
	print("== habilidade nova na aba Tiro")
	main.call("show_screen", &"pet")
	await _quiet()
	main.call("_chef_notice", 2)
	await wait(1.0)
	var strip: Node = main.get("_hud").next_step.strip
	check(str(main.get("_notice").call("node_on_screen").name) != "GoldNotice", "na aba Tiro o aviso usa a própria faixa")
	await tap(strip.find_child("StepOpen", true, false))
	await wait(2.5)
	check(_skills_on(), "Ver leva à cozinha, já nas habilidades")
