extends SceneTree
## Joga a primeira semana com o robô de sessões e mostra que nome cada passo recebeu (não é teste).
## Serve para achar ação sem nome e para medir quanto histórico uma pessoa gera. `-- --profile=regular [--out=arquivo.json]`
func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var profile := "regular"
	var out := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--profile="): profile = arg.get_slice("=", 1)
		if arg.begins_with("--out="): out = arg.get_slice("=", 1)
	root.get_node("SaveManager").free()
	var state := root.get_node("GameState")
	state.set_script(load("res://tests/helpers/week_story_clock.gd"))
	state.set_clock(1792411200.0)
	seed(1)
	state.reset()
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/cloud.json"))
	var rec := StepRecorder.new(state, config)
	rec.clock = func() -> int: return int(state.now() * 1000.0)
	rec.begin(0)
	state.count_tap = rec.tap
	var events := root.get_node("Events")
	events.state_changed.connect(rec.close)
	events.chapter_completed.connect(func(i: int) -> void: rec.note("marco", "capitulo:%d" % i))
	events.grew.connect(func(p: String) -> void: rec.note("marco", "fase:" + p))
	events.quest_completed.connect(func(id: String) -> void: rec.note("marco", "missao:" + id))
	var bot = load("res://tests/helpers/week_session_route.gd").new(state, root.get_node("Database"), Callable())
	bot.measure_sessions(profile)
	var kinds := {}
	var days := {}
	var lost := {}
	for s: Array in rec.steps:
		kinds[s[2]] = int(kinds.get(s[2], 0)) + 1
		days[int(s[1]) / 86400000] = int(days.get(int(s[1]) / 86400000, 0)) + 1
		if s[2] == "sem_motivo":
			lost[str(s[6])] = int(lost.get(str(s[6]), 0)) + 1
	var sum := rec.opening.duplicate()
	for s: Array in rec.steps:
		if s[6] is Dictionary:
			for key: String in s[6]: sum[key] = int(sum.get(key, 0)) + int(s[6][key])
	var wrong: Array = state.inventory.counts.keys().filter(func(id: String) -> bool: return int(sum.get(id, 0)) != state.inventory.count(id))
	print("PASSOS %d, por dia %s" % [rec.steps.size(), str(days.values())])
	print("TIPOS ", kinds)
	print("SEM MOTIVO ", lost)
	print("LIVRO moedas %d = jogo %d, itens diferentes %s" % [int(sum.coins), state.coins, str(wrong)])
	if out != "":
		var file := FileAccess.open(out, FileAccess.WRITE)
		file.store_string(JSON.stringify({"jogo": state.game_id, "inicio": rec.opening, "passos": rec.steps, "capitulo": state.progress.chapter_index(), "fase": state.growth.phase, "moedas": state.coins}))
	quit()
