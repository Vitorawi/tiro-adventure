extends SceneTree
## Capturas das paredes da Casa e das visitas de amigos (NÃO é teste; precisa de janela):
##   godot --path game --resolution 720x900 -s res://tests/house_walls_shots.gd
## Sai em build/screenshots/house_walls/, em 4x o tamanho da sala.

const ZOOM := 4.0
const CREAM := Color("#f3e3c3")
const CASA := "res://assets/sprites/areas/house/casa/"
const PHOTOS := ["h_arrival", "f_bath", "h_growth_puppy"]

var state: Node
var db: Node
var decor: GDScript
var walls := {
	"height_chart": {"decor": "chart", "wall": "left", "ruler": [4, 201, 54]},
	"memory_shelf": {"decor": "shelf", "wall": "right", "shelf": [20, 11, 212]},
	"photo_wall": {"decor": "wall", "wall": "right",
		"slots": [[42.3, 64.2, 43, 43, 5.6], [104.2, 67.2, 42.5, 42.5, 0], [166.6, 62.8, 42.5, 42.5, -6]]},
	"gold_frame": {"decor": "frame", "wall": "right", "slots": [[46.5, 44.8, 58, 55, 0]]},
}


func _initialize() -> void:
	_run.call_deferred()
	create_timer(90, true, false, true).timeout.connect(func() -> void: quit(1))


func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	decor = load("res://scripts/ui/house_decor.gd")
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/house_walls")
	DirAccess.make_dir_recursive_absolute(folder)
	state.reset()
	state.progress.seen["intro"] = true

	# Régua: 1, 3 e 6 fases vividas.
	var rulers: Array[Image] = []
	for count in [1, 3, 6]:
		var phases: Array = db.growth.phases
		state.growth.ceremonies = {}
		for i in range(1, count):
			state.growth.ceremonies[str(phases[i].id)] = {"at": 1.0}
		state.growth.phase = str(phases[count - 1].id)
		rulers.append(await _shot(["height_chart"], Vector2i(140, 500)))
	_save(rulers, folder + "/regua.png")

	# Prateleira: 1 e 6 lembranças.
	state.growth.phase = "adult"
	var shelves: Array[Image] = []
	state.growth.delivered = {"teething": {"courage_medal": 0}}
	state.progress.owned.erase("memory_shelf")
	state.growth.delivered = {"teething": {"chew_ring": 1}}
	var one: Image
	var all_items: Array = db.house.shelf
	db.house.shelf = [all_items[0]]
	one = await _shot(["memory_shelf"], Vector2i(440, 400))
	shelves.append(one)
	db.house.shelf = all_items
	state.growth.delivered = {"teething": {"chew_ring": 1, "stick_chew": 1, "soft_brush": 1, "courage_medal": 1}}
	for i in 12:  # 12 fotos trazem a câmera
		state.dev_take_photo(str(db.album.photos[i].id), 1)
	state._changed()
	shelves.append(await _shot(["memory_shelf"], Vector2i(440, 400)))
	_save(shelves, folder + "/prateleira.png")

	# Parede de fotos: 0, 1 e 3; moldura vazia e com foto.
	for i in 18:
		state.dev_take_photo(str(db.album.photos[i].id), 1)
	for i in PHOTOS.size():
		state.dev_take_photo(PHOTOS[i], i + 1)
	var photo_walls: Array[Image] = []
	for count in [0, 1, 3]:
		state.album.wall.clear()
		state.album.wall.append_array(PHOTOS.slice(0, count))
		photo_walls.append(await _shot(["photo_wall"], Vector2i(400, 450)))
	_save(photo_walls, folder + "/parede.png")
	var frames: Array[Image] = []
	for id: String in ["", "f_bath"]:
		state.album.main_photo = id
		frames.append(await _shot(["gold_frame"], Vector2i(200, 300)))
	_save(frames, folder + "/moldura.png")

	await _friends(folder)
	print("HOUSE WALLS SHOTS: ", folder)
	quit(0)


func _view(size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var back := ColorRect.new()
	back.color = CREAM
	back.size = Vector2(size)
	view.add_child(back)
	root.add_child(view)
	return view


func _grab(view: SubViewport) -> Image:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	view.queue_free()
	return image


## Uma peça de parede como a sala monta (sprite a 0,5, decor filho), em `ZOOM`.
func _shot(ids: Array, size: Vector2i) -> Image:
	var view := _view(size)
	for id: String in ids:
		var sprite := Sprite2D.new()
		sprite.texture = load(CASA + id + ".png")
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.centered = false
		sprite.offset = -Vector2(sprite.texture.get_width() / 2.0, sprite.texture.get_height())
		sprite.scale = Vector2.ONE * 0.5 * ZOOM
		sprite.position = Vector2(size.x / 2.0, size.y - 10.0)
		var node: Node2D = decor.new()
		node.configure(walls[id], sprite.texture.get_size())
		sprite.add_child(node)
		view.add_child(sprite)
	return await _grab(view)


func _friends(folder: String) -> void:
	var script: GDScript = load("res://scripts/world/iso_friend.gd")
	var ids: Array = script.get_script_constant_map().HEIGHTS.keys()
	var cell := Vector2(330, 390)
	# Colunas: sentado, quatro instantes do passo e farejando; duas linhas por amigo (direita e esquerda).
	var view := _view(Vector2i(int(cell.x) * 6, int(cell.y) * ids.size() * 2))
	for row in ids.size() * 2:
		var facing := &"se" if row % 2 == 0 else &"sw"
		for column in 6:
			var friend: Node2D = script.new()
			friend.auto_advance = false
			view.add_child(friend)
			friend.setup(ids[row / 2], 1)
			friend.scale = Vector2.ONE * ZOOM
			friend.position = Vector2(cell.x * (column + 0.5), cell.y * (row + 1) - 20.0)
			if column == 0:
				friend.pose("sit", facing)
			elif column == 5:
				friend.pose("sniff", facing)
			else:
				friend.walk(facing, Vector2.RIGHT, [3.0, 9.0, 16.0, 22.0][column - 1], 1.0)
			friend.advance(0.2)
	(await _grab(view)).save_png(folder + "/amigos.png")


## Junta as capturas lado a lado.
func _save(images: Array[Image], path: String) -> void:
	var width := 0
	var height := 0
	for image in images:
		width += image.get_width() + 8
		height = maxi(height, image.get_height())
	var sheet := Image.create_empty(width, height, false, images[0].get_format())
	sheet.fill(Color("#8a7a66"))
	var x := 0
	for image in images:
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(x, 0))
		x += image.get_width() + 8
	sheet.save_png(path)
