## AMOSTRA do Sítio de noite (não é do jogo): copie para game/tests/ e rode como o farm_life_shots.gd.
extends SceneTree
## Fotos do Sítio vivo (NÃO é teste; não grava o save pessoal). Sem --headless, com a tela em pé:
##   godot --path game --resolution 390x844 -s res://tests/farm_life_shots.gd -- --out=<pasta> [--stage=start|late] [--only=a,b] [--hud]
## Cada foto é um lugar da sala: nome -> [x, y, zoom]; zoom 0 = o enquadramento de abertura.

const PLACES := {
	"abertura": [0, 0, 0], "longe": [950, 800, 0.0001], "casa": [930, 800, 1.6], "horta": [950, 1010, 1.5], "quintal": [720, 600, 1.4],
	"jardim": [1290, 760, 1.4], "oficinas": [400, 420, 1.1], "guardar": [450, 1140, 1.3], "animais": [1350, 330, 1.0], "galinhas": [1440, 440, 1.9], "vacas": [1180, 260, 1.6], "sapo": [1690, 1090, 1.7],
	"lagoa": [1600, 1130, 1.1], "pomar": [1450, 960, 1.4], "ponte": [941, 390, 1.6], "feirante": [1800, 800, 1.5], "rio": [600, 230, 1.0], "vale": [990, -500, 0.45], "ceu": [600, -1500, 0.5], "frente": [990, 2300, 0.5], "beira": [400, 60, 0.6], "campo": [1500, 1700, 0.6],
}
const LATE := ["silo", "warehouse", "workbench", "greenhouse", "orchard", "chicken_coop", "cow_barn", "mill", "dairy", "farm"]

var state: Node
var main: Node


func _initialize() -> void:
	_run.call_deferred()
	create_timer(240).timeout.connect(func() -> void: quit(1))


func _arg(id: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % id):
			return arg.get_slice("=", 1)
	return fallback


func _run() -> void:
	await process_frame
	root.get_node("SaveManager").set_process(false)
	state = root.get_node("GameState")
	state.call("dev_start_teething")
	for npc: String in ["bloblo", "merchant", "nina", "guide"]:
		state.get("progress").seen["npc_intro:" + npc] = true
	for id: String in LATE:
		if _arg("stage", "late") == "late":
			state.get("progress").owned[id] = true
		else:
			state.get("progress").owned.erase(id)
	if _arg("stage", "late") == "late":
		state.set("animals", {"chicken_white": 2, "chicken_brown": 1, "chicken_black": 1, "cow_white": 1, "cow_spotted": 1})
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	for _i: int in 6:
		await process_frame
	RenderingServer.render_loop_enabled = false  # sem placa de vídeo: só desenha na hora da foto
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await create_timer(1.6).timeout
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		if main.get(member) is CanvasLayer:
			(main.get(member) as CanvasLayer).hide()
	var room: Control
	for view: Node in get_nodes_in_group("room_views"):
		if view.get("room_id") == "farm":
			room = view as Control
	if not "--hud" in OS.get_cmdline_user_args():
		main.call("set_hud_hidden", "shots", true)
		main.call("set_tabs_hidden", "shots", true)
		for piece: String in ["WorldBar", "RecenterButton"]:
			var node := main.find_child(piece, true, false) as CanvasItem
			if node:
				node.modulate.a = 0.0
	_night(room)
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/%s/" % _arg("out", "farm_life"))
	DirAccess.make_dir_recursive_absolute(folder)
	var only := _arg("only", "").split(",", false)
	for place: String in PLACES:
		if not only.is_empty() and not place in only:
			continue
		var at: Array = PLACES[place]
		if float(at[2]) > 0.0:
			room.call("_tween_camera", Vector2(at[0], at[1]), float(at[2]), 0.0)
		await create_timer(0.7).timeout
		RenderingServer.render_loop_enabled = true
		for _i: int in 3:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(folder + place + ".jpg", 0.9)
		RenderingServer.render_loop_enabled = false
	quit(0)


func _night(room: Control) -> void:
	for n: Node in get_nodes_in_group("world_callouts") + get_nodes_in_group("world_balloons"):
		if n is CanvasItem:
			(n as CanvasItem).self_modulate.a = 0.0
			(n as CanvasItem).modulate.a = 0.0
	var dark := CanvasModulate.new()
	dark.color = Color(0.36, 0.47, 0.88)
	root.add_child(dark)
	var world: Node2D = room.get("_world") if room.get("_world") is Node2D else null
	print("WORLD ", world)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/farm_life.json"))
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(.6, .6, .6, 1), Color(.16, .16, .16, 1), Color(0, 0, 0, 1)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 128
	t.height = 128
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(.5, .5)
	t.fill_to = Vector2(1, .5)
	var spots: Array = []
	for row: Array in (data["alive"] as Array).filter(func(r: Array) -> bool: return r[0] in ["lanterna", "fogueira", "fogo", "chama"]):
		spots.append([Vector2(row[1], float(row[2]) - 44.0), 2.6, 0.95])
	for w: Array in data["windows"]:
		spots.append([Vector2(w[0], w[1]), 1.0, 0.75])
	for s: Array in spots:
		var l := PointLight2D.new()
		l.texture = t
		l.position = s[0]
		l.texture_scale = s[1]
		l.energy = s[2]
		l.color = Color(1.0, 0.66, 0.28)
		world.add_child(l)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	seed(4)
	for i: int in 160 + spots.size():
		var f := Sprite2D.new()
		f.texture = t
		f.material = add
		f.z_index = 60
		if i < spots.size():
			f.position = spots[i][0]
			f.scale = Vector2.ONE * .24
			f.modulate = Color(1.9, 1.2, .45)
		else:
			f.position = Vector2(randf_range(0, 1950), randf_range(100, 1900))
			f.scale = Vector2.ONE * randf_range(.05, .1)
			f.modulate = Color(3.0, 3.0, .9)
		world.add_child(f)
