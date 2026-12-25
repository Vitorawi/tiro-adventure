extends SceneTree
## `QuestArt`: toda missão e toda linha de Hoje, semanal e desafio tem desenho; nos primeiros capítulos nenhum é o
## genérico; prêmios na ordem certa, com a sacola quando há tipos demais.

var failures := 0
var db: Node
var art: GDScript


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, context: String) -> void:
	if not ok:
		failures += 1
		push_error("QuestArt: " + context)


func _goal(goal: Dictionary, context: String, early: bool) -> void:
	check(art.call("goal", goal) is Texture2D, context + ": sem desenho")
	if early:
		check(not art.call("is_generic", goal), context + ": desenho genérico")


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	root.get_node("GameState").call("reset")
	db = root.get_node("Database")
	art = load("res://scripts/ui/quest_art.gd")
	var quests: Dictionary = db.get("quests")
	for id: String in quests:
		var quest: Dictionary = quests[id]
		var chapter := int(quest.get("chapter", quest.get("requirements", {}).get("chapter", 0)))
		var shared := str(quest.get("shared_with", ""))
		if quests.has(shared):
			chapter = int(quests[shared].get("chapter", chapter))
		for goal: Dictionary in quest.goals:
			_goal(goal, "%s %s:%s" % [id, goal.get("type", ""), goal.get("key", "")], chapter <= 17)
	# Hoje (refeições e a atividade do dia), diárias, semanais, ingrediente e desafio.
	for id: String in db.get("week_routine").daily:
		_goal({"type": "meal" if id in ["sun", "moon"] else "stat", "key": id}, "Hoje " + id, true)
	for kind: String in ["daily", "weekly"]:
		var missions: Dictionary = db.get("routines")[kind].missions
		for id: String in missions:
			_goal({"type": "stat", "key": str(missions[id].goal.key)}, kind + " " + id, true)
	_goal({"type": "stat", "key": "ingredient_of_day"}, "ingrediente do dia", true)
	for day: Dictionary in db.get("week_story").days:
		_goal({"type": "stat", "key": str(day.counter)}, "desafio " + str(day.counter), true)
	for npc: String in ["lais", "bloblo", "nina", "merchant", "guide", "artisan", "tiro"]:
		var look: Dictionary = art.call("look", npc)
		check(str(look.tag) != "" and (look.tint as Array).size() == 2, npc + ": etiqueta e cores")
		check(art.call("face", npc) is Texture2D, npc + ": rosto")
		if npc != "tiro":
			check(art.call("person", npc) is Texture2D, npc + ": pessoa")
	check(float(art.call("look", "nina").dx) == 8.0 and art.call("look", "lais").level == Color("#ff9d78"), "dx e cor do nível no npcs.json")
	_prizes()
	print("quest_art_test: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


func _prizes() -> void:
	var list: Array = art.call("prizes", {"coins": 15, "items": {"bolt": 1}}, 1)
	check(list.map(func(entry: Dictionary) -> String: return entry.kind) == ["bone", "coin", "item"], "ordem ossinho, moeda, item")
	check(str(art.call("prize_words", list)) == "1 passo, 15 moedas e 1 parafuso", "palavras: " + str(art.call("prize_words", list)))
	var many: Array = art.call("prizes", {"coins": 5, "items": {"bolt": 2, "carrot": 3, "egg": 1}}, 1)
	check(many.size() == 3 and many[2].kind == "bag" and int(many[2].amount) == 6, "tipos demais viram sacola")
	check((art.call("prizes", {}) as Array).is_empty(), "sem prêmio, lista vazia")
