class_name WallPhoto
extends Button
## O quadro da parede (`AlbumButton`): a foto escolhida (ou a mais nova já aberta; só com carta fechada, o verso).
## Toque abre o Álbum; o selo avisa novidade. Fica por cima do quadro pintado do quarto.

const SIZE := Vector2(74, 84)
const WINDOW := Rect2(7, 7, 60, 60)
const BACK := "res://assets/sprites/ui/album/card_back.png"

var badge: Label
var _window: Panel
var _signature: Array = []


func _init() -> void:
	name = "AlbumButton"
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = SIZE / 2.0
	rotation_degrees = -2.5
	for style: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	HomeUi.pic(self, "nova_photo_frame", Rect2(-14, -14, 102, 112), "PhotoArt")
	# Recorte de cantos 4 px: a própria moldura do recorte é a máscara.
	_window = Panel.new()
	_window.name = "PhotoWindow"
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.position = WINDOW.position
	_window.size = WINDOW.size
	_window.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_window.add_theme_stylebox_override("panel", UiKit.surface(Color.WHITE, 4))
	add_child(_window)
	pressed.connect(func() -> void: AlbumScreen.open())
	Motion.press(self)


func _ready() -> void:
	badge = UiKit.alert_badge()
	badge.name = "AlbumNewBadge"
	badge.position = Vector2(SIZE.x - 14.0, -8)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(badge)
	badge.reset_size()


## A foto do quadro: a escolhida; sem escolha, a mais nova já aberta; "" = só o verso.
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
	_signature = signature
	set_meta("photo", id)
	for child: Node in _window.get_children():
		_window.remove_child(child)
		child.queue_free()
	var art: Texture2D = null
	if id == "":
		art = load(BACK) as Texture2D
	else:
		art = PhotoCard.art_for(id, int(signature[1]))
	if art == null:  # foto montada (sem ilustração): a polaroide inteira, reduzida
		var card := PhotoCard.make(id, WINDOW.size.x, {"effects": false, "thumb": true})
		_window.add_child(card)
		return
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.texture = art
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size = WINDOW.size
	_window.add_child(picture)
