extends SceneTree
## Capturas das recompensas das lendas (NÃO é teste; sem save pessoal). Rodar SEM --headless, uma vez por resolução:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/legend_rewards_shots.gd
## PNGs em build/screenshots/pesca_v2/lendas/<caso>_<largura>x<altura>.png.

const LEGENDS: Array[String] = ["legend_barriguda", "legend_relampago", "legend_vovo"]
const OUT := "res://../build/screenshots/pesca_v2/lendas/"

var state: Node
var main: Node


func _initialize() -> void:
	_run.call_deferred()
	create_timer(150.0).timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		quit(1))


func _quiet() -> void:
	main.set("_chapter_done", 0)
	main.set("_announce_pending", false)
	main.set("_modal_queue", [] as Array[Callable])
	main.get("_photo_queue").clear()
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer: (node as CanvasLayer).hide()
	state._mark_all_seen()
	for child: Node in main.find_children("Toast", "", true, false):
		(child as CanvasItem).hide()


func _shot(id: String) -> void:
	await create_timer(0.8).timeout
	_quiet()
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(folder)
	var image := root.get_texture().get_image()
	image.save_png("%s%s_%dx%d.png" % [folder, id, image.get_width(), image.get_height()])


func _catch(legend: String) -> void:
	state.fishing.legends[legend] = {"count": 1, "best_at": state.now(), "day": 0}
	state._album_event("fished", {"item": legend})
	state._changed()


func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer: child.queue_free()
	saver.set("_save_path", str(load("res://scripts/util/build_info.gd").call("data_dir")) + "legend_shots_descartavel.json")
	state = root.get_node("GameState")
	state.reset()
	state.progress.seen["intro"] = true
	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	root.get_node("Events").quest_completed.disconnect(Callable(main, "_on_quest_completed"))
	root.get_node("Events").chapter_completed.disconnect(Callable(main, "_on_chapter_completed"))
	state.dev_unlock_everything()
	state.growth.phase = "puppy"
	# Sem o brilho de "lugar novo" (aparece só até o primeiro toque em cada móvel).
	var keys: Array[String] = []
	for place: String in root.get_node("Database").worlds.house.places:
		keys.append_array(["ui:place_tapped:house:" + place, "ui:places_entered:house"])
	state.mark_seen(keys)
	_quiet()
	main.call("_on_world_requested", "house", "")
	await create_timer(1.5).timeout
	await _shot("a_casa_0")
	_catch("legend_barriguda")
	await _shot("b_casa_1")
	_catch("legend_relampago")
	_catch("legend_vovo")
	await _shot("c_casa_3")
	var album: Variant = load("res://scripts/ui/album_screen.gd")
	var viewer: Variant = load("res://scripts/ui/card_viewer.gd")
	for legend: String in LEGENDS:
		state.open_photo_card("a_" + legend)
	state.dev_take_photo("s_golden_fish")
	_quiet()
	album.open("tricks")
	await _shot("d_album")
	for lane: Node in main.find_children("*", "Control", true, false):
		if lane.has_method("scroll_to_show") and (lane as Control).is_visible_in_tree():
			lane.call("move_to", 100000.0)
	await _shot("d_album_fim")
	for id: String in ["a_legend_barriguda", "a_legend_relampago", "a_legend_vovo", "s_golden_fish"]:
		var card: Variant = viewer.open(id)
		await _shot("e_carta_" + id)
		(viewer.current as Node).call("close")
		await create_timer(0.4).timeout
	quit()
