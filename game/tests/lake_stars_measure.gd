extends SceneTree
## Quantas pescarias e minutos até 8, 12 e 25 estrelas na lagoa, por perfil de robô. NÃO é teste.

const LakePlay := preload("res://tests/helpers/lake_play.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var state: Node = root.get_node("GameState")
	for skill: String in ["beginner", "medium", "good"]:
		for turn in 3:
			state.call("reset")
			seed(turn + 11)
			state.call("dev_content_day", 10)
			state.call("give_rod", "bamboo_rod")
			state.get("progress").stats["lake_cast_seed"] = turn
			var seconds := 0.0
			var line := "%s %d:" % [skill, turn]
			var marks := [4, 8, 12, 16]
			for go in 22:
				state.get("inventory").add("bait_worm", 3)
				for item: String in state.get("inventory").counts.keys():
					if item.begins_with("fish_"): state.get("inventory").counts.erase(item)
				var out: Dictionary = LakePlay.fish(state, {"bait": "bait_worm", "skill": skill})
				if str(out.get("error", "")) != "":
					line += " ERRO " + str(out.error)
					break
				seconds += float(out.seconds)
				while not marks.is_empty() and int(state.call("lake_star_total")) >= int(marks[0]):
					line += "  %d★ em %d (%.1f min)" % [marks.pop_front(), go + 1, seconds / 60.0]
				if marks.is_empty(): break
			print(line, "  fim ", state.call("lake_star_total"))
	quit()
