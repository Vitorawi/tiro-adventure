class_name AlbumButton
extends SideButton
## O botão do Álbum (`AlbumButton`): o quadro de madeira pendurado na parede do quarto, com a foto escolhida em "Pôr na
## Home" (ou a mais nova já revelada). Antes da primeira foto, o desenho do álbum num disco. Toque abre o Álbum; o selo
## avisa novidade.

const ICON := "res://assets/sprites/ui/home/codex_icon_album.png"
const WALL_FRAME := "res://assets/sprites/ui/home/home_quadro.png"
## O quadro dentro do botão (na proporção do desenho, 320 × 384) e a janela dele, em fração do quadro.
const FRAME := Rect2(-9, -7, 94, 112.8)
const WINDOW := Rect2(0.1875, 0.3646, 0.6188, 0.4245)
const TALL := 116.0

var _frame := Control.new()
var _swing: Tween
var _signature: Array = []


func _init() -> void:
	super("AlbumButton", "Álbum", "AlbumNewBadge")
	_frame.name = "Frame"
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.position = FRAME.position
	_frame.size = FRAME.size
	_frame.pivot_offset = Vector2(FRAME.size.x / 2.0, 7.0)
	_frame.visible = false
	add_child(_frame)
	move_child(_frame, _disc.get_index() + 1)
	pressed.connect(func() -> void: AlbumScreen.open())


## A foto da capa: a escolhida; sem escolha, a mais nova já aberta; "" = nenhuma aberta.
static func shown_id() -> String:
	var chosen := GameState.featured_photos()
	if not chosen.is_empty():
		return chosen[-1]
	var newest := ""
	var at := -1.0
	for id: Variant in GameState.album.photos:
		var key := str(id)
		if GameState.photo_rarity(key) > 0 and float(GameState.photo_info(key).get("at", 0.0)) > at:
			at = float(GameState.photo_info(key).get("at", 0.0))
			newest = key
	return newest


func sync() -> void:
	badge.visible = AlbumScreen.has_new()
	var id := shown_id()
	var signature: Array = [id, GameState.photo_shown_rarity(id) if id != "" else 0]
	if signature == _signature:
		return
	var changed := not _signature.is_empty() and id != str(get_meta("photo", ""))
	_signature = signature
	set_meta("photo", id)
	var path := PhotoCard.art_resource_path(id, int(signature[1])) if id != "" else ""
	_show_art(PhotoCard.art_for(id, int(signature[1])) if path != "" else null)
	if path != "" and not AlbumArt.local(path):  # jogo publicado: a foto é baixada; até chegar fica o desenho do álbum
		AlbumArt.request(path, _arrived.bind(weakref(self), signature))
	if changed:
		pop()


## A foto baixada chegou (`null` = sem internet: continua o desenho do álbum).
static func _arrived(texture: Texture2D, ref: WeakRef, signature: Array) -> void:
	var button := ref.get_ref() as AlbumButton
	if button != null and texture != null and button._signature == signature:
		button._show_art(texture)


## `texture` = a foto no quadro pendurado na parede. `null` (nenhuma foto, ou a arte ainda não chegou ao aparelho) = o
## desenho do álbum no disco, como o Caderninho.
func _show_art(texture: Texture2D) -> void:
	for host: Control in [art, _frame]:
		for child: Node in host.get_children():
			host.remove_child(child)
			child.queue_free()
	_disc.visible = texture == null
	_frame.visible = texture != null
	size = Vector2(SIZE.x, SIZE.y if texture == null else TALL)
	custom_minimum_size = size
	pivot_offset = size / 2.0
	for piece: String in ["SidePlate", "Caption"]:
		var node := get_node(piece) as Control
		node.position = Vector2(0, 48.0 if piece == "Caption" else 49.0) if texture == null else Vector2(FRAME.get_center().x - 42.0, TALL - (26.0 if piece == "Caption" else 25.0))
	if badge.is_inside_tree(): _place_badge()
	if texture == null:
		var icon_texture := load(ICON) as Texture2D
		var wide := ART_H * float(icon_texture.get_width()) / icon_texture.get_height()
		_picture(art, icon_texture, Rect2(-wide / 2.0, -ART_H / 2.0, wide, ART_H), "AlbumIcon")
		return
	var shade := _picture(_frame, load(WALL_FRAME) as Texture2D, Rect2(Vector2(2, 4), FRAME.size), "FrameShade")
	shade.modulate = Color(0.24, 0.1, 0.02, 0.26)
	var picture := _picture(_frame, texture, Rect2(WINDOW.position * FRAME.size - Vector2.ONE, WINDOW.size * FRAME.size + Vector2.ONE * 2.0), "Picture")
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	# A janela do quadro é branca: a moldura entra por baixo e a foto por cima dela.
	var frame := _picture(_frame, load(WALL_FRAME) as Texture2D, Rect2(Vector2.ZERO, FRAME.size), "WallFrame")
	_frame.move_child(frame, 1)


## O quadro balança no prego; o disco dá um pulinho.
func pop() -> void:
	if not _frame.visible:
		super()
		return
	if _swing != null: _swing.kill()
	_frame.rotation = 0.0
	if Motion.reduced or not is_visible_in_tree(): return
	_swing = create_tween()
	for turn: float in [8.0, -6.0, 3.5, -1.5, 0.0]:
		_swing.tween_property(_frame, "rotation", deg_to_rad(turn), 0.19).set_trans(Tween.TRANS_SINE)


func _ready() -> void:
	super()
	_place_badge()


func _place_badge() -> void:
	badge.position = (Vector2(FRAME.end.x - 8.0, FRAME.position.y + 28.0) if _frame.visible else Vector2(65, 6)) - badge.size / 2.0


func _process(delta: float) -> void:
	super(delta)
	if not _frame.visible or Motion.reduced or (_swing != null and _swing.is_running()): return
	var p := fmod(_clock, 5.0)  # novidade: o quadro balança de leve a cada 5 s
	_frame.rotation = deg_to_rad(3.5 * sin(p / 0.9 * TAU) * (1.0 - p / 0.9)) if badge.visible and p < 0.9 else 0.0


func _picture(host: Control, texture: Texture2D, rect: Rect2, node_name: String) -> TextureRect:
	var result := TextureRect.new()
	result.name = node_name
	result.texture = texture
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.position = rect.position
	result.size = rect.size
	host.add_child(result)
	return result
