class_name AlbumButton
extends SideButton
## O botão do Álbum (`AlbumButton`): duas fotos de papel com a capa escolhida (ou a mais nova já aberta); só com
## carta fechada, o desenho do álbum. Toque abre o Álbum; o selo avisa novidade.

const ICON := "res://assets/sprites/ui/home/codex_icon_album.png"

var _signature: Array = []


func _init() -> void:
	super("AlbumButton", "Álbum", "AlbumNewBadge")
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


## O desenho do disco: a capa dentro das duas fotos de papel. `null` (nenhuma foto, ou a arte ainda não chegou ao
## aparelho) = o desenho do álbum.
func _show_art(texture: Texture2D) -> void:
	for child: Node in art.get_children():
		art.remove_child(child)
		child.queue_free()
	if texture == null:
		var icon_texture := load(ICON) as Texture2D
		var wide := ART_H * float(icon_texture.get_width()) / icon_texture.get_height()
		_picture(art, icon_texture, Rect2(-wide / 2.0, -ART_H / 2.0, wide, ART_H), "AlbumIcon")
		return
	var back_size := Vector2(35.7, 38.9)
	HomeUi.pic(art, "lado_foto_tras", Rect2(Vector2(3.1, 1.4) - back_size / 2.0, back_size), "PhotoBack")
	var front_size := Vector2(33.2, 37.8)
	var front := Control.new()
	front.name = "PhotoFront"
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.size = front_size
	front.pivot_offset = front_size / 2.0
	front.position = Vector2(-2.2, 0.0) - front_size / 2.0
	front.rotation_degrees = -6.0
	art.add_child(front)
	var picture := _picture(front, texture, Rect2(3.7, 3.7, 25.8, 24.7), "Picture")
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	HomeUi.pic(front, "lado_foto_frente", Rect2(Vector2.ZERO, front_size), "PhotoFrame")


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
