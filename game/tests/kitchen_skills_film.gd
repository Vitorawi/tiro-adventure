extends "res://tests/kitchen_film.gd"
## Filme das habilidades do cozinheiro (NÃO é teste): fila com o tempo, aviso dourado de uma nova, medalhas e botão.
##   godot --path game --resolution 720x1474 --fixed-fps 30 -s res://tests/kitchen_skills_film.gd -- --quadros=<pasta>


func _run() -> void:
	cook = load("res://scripts/ui/cook_panel.gd")
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	state.call("dev_jump_to_chapter", 9)
	for id: String in ["stove", "stove_queue", "fridge", "fridge_2", "fridge_3"]:
		state.call("dev_grant_upgrade", id)
	state.get("inventory").call("from_dict", {})
	state.call("dev_give_ingredients", 5)
	state.set("coins", 900)
	state.call("dev_chef_points", 38)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	_build_finger()
	await wait(1.0)
	_quiet()
	main.call("_on_world_requested", "house", "")
	main.call("show_screen", &"map")
	await wait(1.2)
	_quiet()
	(main.get("_notice").get("_queue") as Array).clear()
	main.get("_notice").call("finish_current")
	house = main.find_child("World_house", true, false) as Control
	house.call("open_station_tray", "stove", "puppy_mash")
	await wait(0.8)
	recording = true
	await wait(0.8)
	# 1. Cozinhar põe na fila (o tempo corre) e dá o ponto que faltava: chega a habilidade nova.
	await tap(find("QueueButton"))
	await wait(3.2)
	await tap(main.find_child("GoldNotice", true, false).find_child("StepOpen", true, false) as Control)
	await wait(4.2)
	# 2. Uma lá da frente, uma que já tem, e o "Ganhe" que leva a cozinhar.
	await tap(find("Skill_light_hand"))
	await wait(2.4)
	await tap(find("Skill_big_pot"))
	await wait(2.6)
	await tap(find("Skill_queue3"))
	await wait(2.4)
	await tap(find("Earn_cook"))
	await wait(1.6)
	# 3. O botão da cozinha abre as habilidades de novo.
	await tap(find("SkillsButton"))
	await wait(2.0)
	recording = false
	print("QUADROS ", count, " PONTOS ", state.call("chef_info"))
	quit(0)
