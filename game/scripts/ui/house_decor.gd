class_name HouseDecor
extends Node2D
## O que aparece por cima dos objetos da Casa que mudam com a história: riscos da régua (um por fase, na altura
## do Tiro), lembranças na prateleira e fotos nas janelas da parede de fotos e da moldura.
## Fica filho do sprite do objeto: a origem é o meio da base, igual ao sprite. Os desenhos de parede são a arte
## de frente estreitada e inclinada (`wall_transform`); as medidas do `house.json` são dessa arte de frente.

const KIND_CHART := "chart"
const KIND_SHELF := "shelf"
const KIND_WALL := "wall"
const KIND_FRAME := "frame"
## Troféu de lenda: nada a desenhar por cima, só a arte (em 4x) precisa de filtro suave.
const KIND_TROPHY := "trophy"
## Paredes a 30 graus: a largura da arte de frente encolhe para 0,866 e cada unidade dela desce (ou sobe) 0,5.
const NARROW := 0.866
const RISE := 0.5
const DROP := 0.577
## Lembrança de pé na tábua: 20 unidades de sala = 40 px do desenho.
const ITEM_HEIGHT := 40.0
const MARK_WIDTH := 3.0
const OLD_MARK_ALPHA := 0.55

var kind: String = ""
var size: Vector2 = Vector2.ZERO
var wall: String = ""
var slots: Array = []
var shelf: Array = []
var ruler: Array = []
var _snapshot: Array = []
## Artes das fotos à mostra: o desenho guarda só o RID, então alguém precisa segurar a textura.
var _art: Array[Texture2D] = []
var _art_paths: Array[String] = []


## Recebe o objeto do JSON da sala e o tamanho do PNG.
func configure(data: Dictionary, texture_size: Vector2) -> void:
	kind = str(data.get("decor", ""))
	size = texture_size
	wall = str(data.get("wall", ""))
	slots = data.get("slots", [])
	shelf = data.get("shelf", [])
	ruler = data.get("ruler", [])
	_snapshot = []
	if is_node_ready():
		_refresh()


## Leva um ponto (px) da arte de frente para o nó (origem no meio da base do PNG inclinado).
static func wall_transform(side: String, texture_size: Vector2) -> Transform2D:
	var down := 1.0 if side == "right" else -1.0
	var origin := Vector2(-texture_size.x / 2.0, -texture_size.y)
	if side == "left":
		origin.y += roundf(DROP * texture_size.x)
	return Transform2D(Vector2(NARROW, down * RISE), Vector2(0.0, 1.0), origin)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	(get_parent() as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if kind == KIND_TROPHY:
		return
	Events.state_changed.connect(_refresh)
	_refresh()


## Só redesenha quando o que está à mostra muda.
func _refresh() -> void:
	var now: Array = []
	match kind:
		KIND_CHART:
			now = HouseDecor.chart_marks().map(func(mark: Dictionary) -> String: return mark.phase)
		KIND_SHELF:
			now = HouseDecor.shelf_items().map(func(entry: Dictionary) -> String: return entry.id)
		KIND_WALL, KIND_FRAME:
			for id: String in _photo_ids():
				now.append([id, GameState.photo_shown_rarity(id)])
	if now == _snapshot:
		return
	_snapshot = now
	if kind == KIND_SHELF:
		_fill_shelf()
	elif kind in [KIND_WALL, KIND_FRAME]:
		_load_photos()
	queue_redraw()


## No jogo publicado a arte das fotos é baixada (`AlbumArt`): a janela fica vazia até ela chegar.
func _load_photos() -> void:
	_art_paths.clear()
	for id: String in _photo_ids():
		_art_paths.append(PhotoCard.art_resource_path(id, GameState.photo_shown_rarity(id)) if GameState.album.has_photo(id) else "")
	_art.clear()
	_art.resize(_art_paths.size())
	for index in _art_paths.size():
		if _art_paths[index] != "":
			AlbumArt.request(_art_paths[index], HouseDecor._art_arrived.bind(weakref(self), index, _art_paths[index]))


## Chegou tarde (a Casa fechou ou a foto foi trocada): ignora.
static func _art_arrived(texture: Texture2D, ref: WeakRef, index: int, path: String) -> void:
	var decor := ref.get_ref() as HouseDecor
	if decor == null or index >= decor._art_paths.size() or decor._art_paths[index] != path:
		return
	decor._art[index] = texture
	decor.queue_redraw()


func _photo_ids() -> Array[String]:
	var ids: Array[String] = []
	if kind == KIND_WALL:
		ids.assign(GameState.album.wall)
	else:
		ids.append(GameState.album.main_photo)
	return ids


func _draw() -> void:
	if wall == "":
		return
	match kind:
		KIND_CHART:
			_draw_chart()
		KIND_WALL, KIND_FRAME:
			_draw_photos()


## Um risquinho por fase já vivida: a chegada (newborn) e uma por cerimônia de crescimento.
## `frac` = altura de 0 a 1 proporcional ao peso daquela fase.
static func chart_marks() -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	var phases: Array = Database.growth.get("phases", [])
	var heaviest := 0.01
	for phase: Dictionary in phases:
		heaviest = maxf(heaviest, _kilos(str(phase.get("weight", "0"))))
	for index in phases.size():
		var phase: Dictionary = phases[index]
		var id := str(phase.id)
		var at := 0.0
		if index == 0:
			at = GameState.progress.started_at
		elif GameState.growth.ceremonies.has(id):
			at = float(GameState.growth.ceremonies[id].get("at", 0.0))
		else:
			continue
		marks.append({"phase": id, "name": str(phase.get("name", id)), "at": at,
			"weight": str(phase.get("weight", "")), "frac": _kilos(str(phase.get("weight", "0"))) / heaviest})
	return marks


static func date_text(at: float) -> String:
	if at <= 0.0:
		return ""
	var date := Time.get_date_dict_from_unix_time(int(at) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
	return "%02d/%02d" % [date.day, date.month]


static func _kilos(text: String) -> float:
	return float(text.replace(" kg", "").replace(",", "."))


## Itens da prateleira, da esquerda para a direita; só o que já foi entregue aparece.
static func shelf_items() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for entry: Dictionary in Database.house.get("shelf", []):
		var id := str(entry.id)
		var here := GameState.keepsake_delivered(id) if id != "arrival_box" else GameState.house_has("memory_shelf")
		if here:
			items.append(entry)
	if GameState.house_has("old_camera"):
		items.append({"id": "old_camera", "name": "Câmera antiga", "icon": "res://assets/sprites/areas/house/casa/old_camera.png"})
	return items


## Um risco por fase vivida, na altura que o Tiro tinha nela (1 unidade de sala = 2 px do desenho).
func _draw_chart() -> void:
	if ruler.size() < 3:
		return
	draw_set_transform_matrix(HouseDecor.wall_transform(wall, size))
	var marks := HouseDecor.chart_marks()
	for index in marks.size():
		var y := float(ruler[1]) - float(DogLook.figure(marks[index].phase).height) * 2.0
		var color := Palette.ALERT_INK
		if index < marks.size() - 1:
			color.a = OLD_MARK_ALPHA
		draw_line(Vector2(float(ruler[0]) + 4.0, y), Vector2(float(ruler[2]) - 4.0, y), color, MARK_WIDTH, true)


## A arte da carta escolhida direto na janelinha do desenho; sem foto fica a janela vazia do PNG.
func _draw_photos() -> void:
	var base := HouseDecor.wall_transform(wall, size)
	for index in mini(slots.size(), _art.size()):
		var art := _art[index]
		if art == null:
			continue
		var slot: Array = slots[index]
		var window := Vector2(float(slot[2]), float(slot[3]))
		# Recorte central na proporção da janela: nada esticado.
		var native := art.get_size()
		var crop := window * minf(native.x / window.x, native.y / window.y)
		draw_set_transform_matrix(base * Transform2D(deg_to_rad(float(slot[4])), Vector2(float(slot[0]), float(slot[1]))))
		draw_texture_rect_region(art, Rect2(-window / 2.0, window), Rect2((native - crop) / 2.0, crop))
		# Contorno com antisserrilhado: a borda inclinada da foto sem ele fica em escada.
		draw_rect(Rect2(-window / 2.0, window), Color(Palette.INK_SOFT, 0.45), false, 1.5, true)


## Lembranças em pé (sem inclinar), espaçadas por igual e apoiadas na linha da tábua.
func _fill_shelf() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if wall == "" or shelf.size() < 3:
		return
	var items := HouseDecor.shelf_items()
	var base := HouseDecor.wall_transform(wall, size)
	var step := (float(shelf[2]) - float(shelf[0])) / maxf(1.0, float(items.size()))
	for index in items.size():
		var entry: Dictionary = items[index]
		var texture: Texture2D = load(str(entry.icon)) if entry.has("icon") else Database.item_icon(str(entry.id))
		if texture == null:
			continue
		# Só a parte desenhada da imagem: a sobra transparente faria a peça flutuar.
		var used := UiKit.used_rect(texture)
		var sprite := Sprite2D.new()
		sprite.name = "Item_" + str(entry.id)
		sprite.texture = texture
		sprite.texture_filter = UiKit.filter_for(texture)
		sprite.region_enabled = true
		sprite.region_rect = used
		sprite.centered = false
		sprite.offset = Vector2(-used.size.x / 2.0, -used.size.y)
		sprite.scale = Vector2.ONE * minf(ITEM_HEIGHT / used.size.y, (step * NARROW - 1.0) / used.size.x)
		sprite.position = base * Vector2(float(shelf[0]) + step * (index + 0.5), float(shelf[1]))
		add_child(sprite)
