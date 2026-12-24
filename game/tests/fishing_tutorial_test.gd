extends SceneTree
## Pesca: capítulos da vovó (vara, minhocas na banca) com o Sítio de verdade. A tela da lagoa e a primeira pesca com a
## vovó são testadas em `lake_game_test`. Sem SaveManager.
## --headless --path game -s res://tests/fishing_tutorial_test.gd

var failures := 0
var state: Node
var events: Node
var main: Control


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("PESCA_TUTORIAL: " + message)


func _fishing() -> RefCounted:
	return state.get("fishing")


func _inv() -> RefCounted:
	return state.get("inventory")


func _frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func _setup_chapter_two() -> void:
	state.call("cancel_fishing")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("_dev_complete_quest", "bloblo_more_crops")
	state.call("_dev_complete_quest", "growth_1_puppy")
	state.call("_mark_all_seen")
	state.call("dev_week_goto", 3)
	state.call("dev_content_day", 6)
	_inv().call("from_dict", {"bait_worm": 5})  # as iscas do dia da lagoa
	state.call("_changed")


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	Motion.reduced = true
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(4)
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await _frames(4)

	_test_content()
	_test_quests_and_rod()
	await _test_worms()

	print("FISHING TUTORIAL TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


# 0 — as cinco missões e as falas existem nos dados, com as ordens combinadas.
func _test_content() -> void:
	var quests: Dictionary = root.get_node("Database").get("quests")
	for id: String in ["week_bridge", "week_fish", "bloblo_three_fish"]:
		check(quests.has(id), "0: missão %s" % id)
	check(not quests.has("bloblo_rod") and not quests.has("bloblo_first_fish") and not quests.has("bloblo_worms"), "0: a vara, a primeira fisgada e as minhocas saíram da linha da vovó (a vara chega com o capítulo 6)")
	check(int(quests.bloblo_three_fish.order) > int(quests.bloblo_eggs.order) and quests.bloblo_three_fish.requirements.chapter == 6, "0: os três peixes da vovó esperam o capítulo 6")
	check(int(quests.week_fish.chapter) == 6 and str(quests.week_fish.goals[0].key) == "fish", "0: a História do capítulo 6 conta a pescaria")
	var lines: Dictionary = root.get_node("Database").get("npcs").bloblo.lines
	for key: String in ["lake", "bait", "force", "wait", "bite", "see", "hold", "release", "play", "almost", "result", "outro"]:
		check(str(lines.tutorial.get(key, "")) != "", "0: fala do passo %s" % key)
	for tip: String in ["bubble", "escape", "no_bait"]:
		check(str(lines.tips.get(tip, "")) != "", "0: dica %s" % tip)


# 1 — save no fim do "Mãos na terra": a vara e as minhocas vêm da vovó, uma vez só.
func _test_quests_and_rod() -> void:
	_setup_chapter_two()
	var progress: RefCounted = state.get("progress")
	var active: Dictionary = progress.call("active_steps")
	check(not active.values().has("bloblo_rod"), "1: a vara da vovó não é missão paralela (%s)" % str(active))
	check(str(progress.call("current_main_quest")) == "week_bridge", "1: a principal é week_bridge (%s)" % str(progress.call("current_main_quest")))
	check(state.call("current_rod") == "bamboo_rod", "1: a vara de bambu chega com a lagoa")
	check(_inv().count("bait_worm") == 5, "1: 5 minhocas")
	check(not bool(_fishing().tutorial.done), "1: o tutorial ainda não terminou")

# 8 — minhocas: o Ir abre a banca na aba Comprar com o pacote escolhido; comprar conclui.
func _test_worms() -> void:
	var places: Script = load("res://scripts/ui/places.gd")
	var target: Dictionary = places.call("goal_target", {"type": "stat", "key": "bought:bait_worm"})
	check(str(target.get("place", "")) == "shop:worm_pack", "8: o Ir leva ao pacote de minhocas (%s)" % str(target))
	state.set("coins", 100)
	var seen: Array[Dictionary] = []
	events.sheet_requested.connect(func(_title: String, content: Variant) -> void:
		var card: Control = content.find_child("Buy_worm_pack", true, false)
		seen.append({"card": card != null, "selected": card != null and bool(card.get_meta("selected", false)), "buy": content.find_child("BuyItem", true, false) != null}))
	places.call("run", "farm", "shop:worm_pack")
	await _frames(4)
	check(not seen.is_empty(), "8: o Ir abre a banca")
	if not seen.is_empty():
		check(bool(seen.back().card) and bool(seen.back().selected), "8: o pacote de minhocas vem escolhido")
		check(bool(seen.back().buy), "8: botão Comprar")
	events.sheet_close_requested.emit()
	await _frames(3)
	check(str(state.call("buy_shop_item", "worm_pack", 1)) == "", "8: comprou")
