extends SceneTree
## Paredes novas da Casa (inclinação, régua, prateleira, fotos), a figura do Tiro por fase e a `IsoFriend`.
var state: Node
var db: Node
var decor: Variant
var dog_look: Variant
var failures := 0
const T0 := 1791936000.0

## Os objetos de parede como o `house.json` novo os traz, com o tamanho do PNG.
const WALLS := {
	"height_chart": {"decor": "chart", "wall": "left", "ruler": [4, 201, 54]},
	"memory_shelf": {"decor": "shelf", "wall": "right", "shelf": [20, 11, 212]},
	"photo_wall": {"decor": "wall", "wall": "right",
		"slots": [[42.3, 64.2, 43, 43, 5.6], [104.2, 67.2, 42.5, 42.5, 0], [166.6, 62.8, 42.5, 42.5, -6]]},
	"gold_frame": {"decor": "frame", "wall": "right", "slots": [[46.5, 44.8, 58, 55, 0]]},
}


func _initialize() -> void:
	_run.call_deferred()
	create_timer(120).timeout.connect(func() -> void: quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Paredes: " + message)


func fresh(phase: String = "newborn") -> void:
	state.test_time = T0
	state.reset()
	state.progress.seen["intro"] = true
	state.growth.phase = phase


## Peça de parede montada como a sala monta: filho de um Sprite2D com o desenho.
func piece(id: String) -> Node2D:
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/sprites/areas/house/casa/%s.png" % id)
	var node: Node2D = decor.new()
	node.configure(WALLS[id], sprite.texture.get_size())
	sprite.add_child(node)
	root.add_child(sprite)
	return node


func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/friend_clock.gd"))
	decor = load("res://scripts/ui/house_decor.gd")
	dog_look = load("res://scripts/ui/dog_look.gd")
	fresh()
	_transform()
	_figures()
	await _chart()
	await _shelf()
	await _photos()
	await _remote_photos()
	_friends()
	await process_frame
	print("HOUSE WALLS TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _transform() -> void:
	for id: String in WALLS:
		var size: Vector2 = (load("res://assets/sprites/areas/house/casa/%s.png" % id) as Texture2D).get_size()
		var side := str(WALLS[id].wall)
		var front := Vector2(size.x / 0.866, size.y - 0.577 * size.x)
		var map: Transform2D = decor.wall_transform(side, size)
		var high := Vector2(-size.x / 2.0, -size.y)
		var low := Vector2(size.x / 2.0, 0.0)
		var bend := 0.577 * size.x
		# Na direita o desenho desce para a direita; na esquerda, sobe.
		var corners := {Vector2.ZERO: high, Vector2(front.x, 0.0): Vector2(low.x, high.y + bend),
			Vector2(0.0, front.y): Vector2(high.x, low.y - bend), front: low}
		if side == "left":
			corners = {Vector2.ZERO: high + Vector2(0.0, bend), Vector2(front.x, 0.0): Vector2(low.x, high.y),
				Vector2(0.0, front.y): Vector2(high.x, low.y), front: low - Vector2(0.0, bend)}
		for point: Vector2 in corners:
			check((map * point).distance_to(corners[point]) <= 1.0, "canto %s de %s: %s != %s" % [point, id, map * point, corners[point]])


func _figures() -> void:
	var expected := {"newborn": ["puppy", 58.0], "puppy": ["puppy", 64.0], "teething": ["young", 70.0],
		"explorer": ["young", 75.0], "young": ["mocinho", 80.0], "adult": ["adult", 84.0]}
	for phase: String in expected:
		var figure: Dictionary = dog_look.figure(phase)
		check(figure.body == expected[phase][0] and figure.height == expected[phase][1], "figura de " + phase)
		check(load("res://scripts/world/iso_figure.gd").has_body(figure.body), "corpo desenhado: " + str(figure.body))
		state.growth.phase = phase
		check(dog_look.figure() == figure, "sem argumento vale a fase atual: " + phase)


func _chart() -> void:
	fresh()
	var node := piece("height_chart")
	var heights: Array = decor.chart_marks().map(func(m: Dictionary) -> float: return dog_look.figure(m.phase).height)
	check(heights == [58.0], "só a chegada no começo")
	state.growth.ceremonies = {"puppy": {"at": T0}, "teething": {"at": T0}}
	state.growth.phase = "teething"
	state._changed()
	await process_frame
	heights = decor.chart_marks().map(func(m: Dictionary) -> float: return dog_look.figure(m.phase).height)
	check(heights == [58.0, 64.0, 70.0], "um risco por fase vivida, na altura dela")
	check(node._snapshot == ["newborn", "puppy", "teething"], "a régua redesenha com a fase nova")
	var ruler: Array = WALLS.height_chart.ruler
	check(float(ruler[1]) - 84.0 * 2.0 > 0.0, "o adulto cabe na régua")
	node.get_parent().queue_free()


func _shelf() -> void:
	fresh("adult")
	var node := piece("memory_shelf")
	await process_frame
	check(node.get_child_count() == 0, "prateleira vazia sem entrega")
	state.inventory.add("stick_chew")
	state.growth.delivered = {"teething": {"chew_ring": 1}}
	state._changed()
	await process_frame
	var names := func() -> Array: return node.get_children().map(func(c: Node) -> String: return str(c.name))
	check(names.call() == ["Item_arrival_box", "Item_chew_ring"], "só o entregue: %s" % [names.call()])
	var shelf: Array = WALLS.memory_shelf.shelf
	var map: Transform2D = decor.wall_transform("right", node.size)
	for sprite: Sprite2D in node.get_children():
		var front := map.affine_inverse() * sprite.position
		check(absf(front.y - float(shelf[1])) < 0.1, "%s apoiada na linha" % sprite.name)
		check(front.x > float(shelf[0]) and front.x < float(shelf[2]), "%s dentro da tábua" % sprite.name)
		check(sprite.rotation == 0.0 and sprite.skew == 0.0, "%s em pé" % sprite.name)
		var used: Rect2 = sprite.region_rect
		check(used.size.y * sprite.scale.y <= 40.5 and is_equal_approx(sprite.scale.x, sprite.scale.y), "%s até 20 unidades" % sprite.name)
		check(sprite.offset.y == -used.size.y, "%s encosta pela arte" % sprite.name)
	var box := node.get_node("Item_arrival_box") as Sprite2D
	check(box.region_rect.size.y < box.texture.get_height() - 8.0, "a sobra da caixinha fica de fora")
	node.get_parent().queue_free()


func _photos() -> void:
	fresh("adult")
	for i in 18:  # a parede pede 6 fotos e a moldura, 18
		state.dev_take_photo(str(db.album.photos[i].id), 1)
	var wall := piece("photo_wall")
	var frame := piece("gold_frame")
	await process_frame
	check(wall._snapshot == [] and frame._snapshot == [["", 0]], "sem foto, nada escolhido")
	for id: String in ["h_arrival", "f_bath", "h_growth_puppy"]:
		state.dev_take_photo(id, 1)
		while state.album.wall.has(id):
			state.unhang_photo(id)
		check(state.hang_photo(id) == "", "pendurar " + id)
	check(state.set_main_photo("f_bath") == "", "foto principal")
	await process_frame
	check(wall._photo_ids() == ["h_arrival", "f_bath", "h_growth_puppy"], "parede na ordem das janelas")
	check(frame._photo_ids() == ["f_bath"], "moldura com a principal")
	check(wall._art.size() == 3 and not wall._art.has(null) and frame._art.size() == 1 and frame._art[0] != null, "arte carregada e guardada")
	check(wall.find_children("*", "Control", true, false).is_empty(), "nada de Control na sala")
	wall.get_parent().queue_free()
	frame.get_parent().queue_free()


## Jogo publicado: a arte da foto não vem no pacote. A janela nasce vazia, recebe a imagem depois, e fechar a Casa
## ou trocar a foto antes da chegada não dá erro nem põe a imagem errada.
func _remote_photos() -> void:
	var album_art: GDScript = load("res://scripts/ui/album_art.gd")
	var card: GDScript = load("res://scripts/ui/photo_card.gd")
	var folder := ProjectSettings.globalize_path("user://house_walls_art")
	DirAccess.make_dir_recursive_absolute(folder)
	var files := {}
	for id: String in ["h_arrival", "f_bath", "h_growth_puppy"]:
		var path: String = card.art_resource_path(id, state.photo_shown_rarity(id))
		files[path] = id + ".webp"
		var image := (load(path) as Texture2D).get_image()
		image.clear_mipmaps()
		check(image.save_webp(folder.path_join(files[path]), true, 0.8) == OK, "grava a arte de teste")
	album_art.set("files", files)
	album_art.set("_map_read", true)
	album_art.set("test_source", folder)
	album_art.set("test_remote", true)
	album_art.call("clear")
	var wall := piece("photo_wall")
	check(wall._art.size() == 3 and wall._art.count(null) == 3, "janelas vazias até a arte chegar")
	var gone := piece("photo_wall")
	gone.get_parent().free()  # a Casa fechou antes
	for i in 30:
		await process_frame
	check(not wall._art.has(null), "as três fotos chegam depois")
	album_art.call("clear")
	var frame := piece("gold_frame")
	check(state.set_main_photo("h_arrival") == "", "troca a foto principal antes de a arte chegar")
	for i in 30:
		await process_frame
	check(frame._art.size() == 1 and frame._art[0] == album_art.get("_cache").get(frame._art_paths[0]), "a moldura fica com a foto nova")
	album_art.set("test_remote", false)
	album_art.set("_map_read", false)
	album_art.call("clear")
	wall.get_parent().queue_free()
	frame.get_parent().queue_free()


func _friends() -> void:
	var script: GDScript = load("res://scripts/world/iso_friend.gd")
	var heights: Dictionary = script.get_script_constant_map().HEIGHTS
	for id: String in heights:
		var friend: Node2D = script.new()
		friend.auto_advance = false
		root.add_child(friend)
		friend.setup(id, 7)
		var sit: Rect2 = load("res://scripts/ui/ui_kit.gd").used_rect(friend._textures.sit)
		check(friend.height() == heights[id], "altura sentado de " + id)
		check(is_equal_approx(-friend.head_top().y, friend.height()), "começa sentado na altura dele: " + id)
		var scaled: float = friend.height() / sit.size.y
		for pose: String in ["sniff", "sit", "sleep", "lie", "wave", "crouch"]:
			friend.pose(pose, &"se")
			check(friend._art == ("sniff" if pose == "sniff" else "sit"), "%s: pose %s" % [id, pose])
			check(is_equal_approx(friend._scale_now(), scaled), "%s: escala única em %s" % [id, pose])
		friend.walk(&"sw", Vector2.LEFT, 5.0, 1.0)
		for i in 10:
			friend.advance(0.05)
		check(friend._sign == -1.0 and friend._art == "walk_0", id + " vira espelhando")
		friend.walk(&"sw", Vector2.LEFT, 18.0, 1.0)
		check(friend._art == "walk_1", id + " troca de quadro a cada 13 unidades")
		friend.walk(&"sw", Vector2.LEFT, 31.0, 1.0)
		check(friend._art == "walk_0", id + " volta ao primeiro quadro")
		check(is_equal_approx(friend._scale_now(), scaled), id + ": andar não muda a escala")
		friend.walk(&"ne", Vector2.UP, 32.0, 1.0)
		for i in 10:
			friend.advance(0.05)
		check(friend._sign == 1.0, id + " volta a olhar para a direita")
		friend.stand(&"ne")
		friend.advance(1.0)
		check(friend._art == "walk_0", id + " ainda em pé")
		friend.advance(0.3)
		check(friend._art == "sit", id + " senta depois de 1,2 s parado")
		friend.react("hop")
		friend.advance(0.2)
		check(friend._lift() > 0.0, id + " pula")
		friend.queue_free()
