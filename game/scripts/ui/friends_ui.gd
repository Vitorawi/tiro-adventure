class_name FriendsUi
extends RefCounted
## "A turma da Praça": o botão redondo do mapa e a tela simples de Amigos (uma linha por amigo). Nenhuma regra mora aqui:
## dar o presente e a vontade da vez vêm do `GameState` (`give_friend`, `friend_wish`, `friend_cook_focus`...).
## A tela é um `FramePanel` ("FriendsScreen"); abre pelo botão do mapa ou pelo serviço "Amigos" do lugar da Praça.

const FACE_PX := 56.0
const ACTION_W := 92.0

## Amigo com o cartão aberto (mostra o próximo prêmio). Só da sessão.
static var open_id := ""


## Ordem das linhas: a de `friends.json → settings.order`, depois qualquer outro amigo.
static func order() -> Array[String]:
	var list: Array[String] = []
	for id: Variant in Database.friends.settings.get("order", []):
		if Database.friends.friends.has(str(id)):
			list.append(str(id))
	for id: String in Database.friends.friends:
		if id not in list:
			list.append(id)
	return list


## Já conhece esse amigo (liberado e encontrado)? Os outros aparecem como "???".
static func known(id: String) -> bool:
	return GameState.friend_unlocked(id) and GameState.friend_met(id)


## O botão do mapa só aparece depois de conhecer o primeiro amigo.
static func available() -> bool:
	for id: String in Database.friends.friends:
		if known(id):
			return true
	return false


## Abre a tela (uma só por vez).
static func open() -> void:
	Events.sheet_requested.emit("Amigos", panel())


## Rosto do amigo: a cabeça recortada do desenho dele sentado (ilustração suave, sem esticar pixel).
static func face(id: String) -> Texture2D:
	var def := GameState.friend_def(id)
	var path := "res://assets/sprites/ui/leash/friend_%s_sit.png" % id
	var sheet := load(path) as Texture2D if ResourceLoader.exists(path) else null
	if sheet == null:
		return load(str(def.portrait)) as Texture2D
	var crop: Array = def.get("face_crop", [])
	if crop.size() != 4:
		return sheet
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(float(crop[0]), float(crop[1]), float(crop[2]), float(crop[3]))
	return atlas


## Silhueta do amigo ainda desconhecido: o cachorro INTEIRO sentado, contido num quadrado (nada de recorte).
static var _shadow_cache: Dictionary = {}


static func silhouette(id: String) -> Texture2D:
	if _shadow_cache.has(id):
		return _shadow_cache[id]
	var path := "res://assets/sprites/ui/leash/friend_%s_sit.png" % id
	var sheet := load(path) as Texture2D if ResourceLoader.exists(path) else null
	if sheet == null:
		return load(str(GameState.friend_def(id).portrait)) as Texture2D
	var image := sheet.get_image()
	var side := maxi(image.get_width(), image.get_height()) + 16
	var square := Image.create(side, side, false, Image.FORMAT_RGBA8)
	square.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i((side - image.get_width()) / 2, side - image.get_height() - 6))
	var texture := ImageTexture.create_from_image(square)
	_shadow_cache[id] = texture
	return texture


## O amigo "???" só aparece na lista depois de o amigo que o apresenta ter pelo menos 2 corações (sem estragar a surpresa).
static func teaser_visible(id: String) -> bool:
	var introducer := str(GameState.friend_def(id).get("requirements", {}).get("introduced_by", ""))
	return introducer == "" or GameState.friend_hearts(introducer) >= 2


## Botão redondo de madeira do mapa (a patinha), com o "!" quando algum amigo pode ganhar o presente agora.
static func button(on_pressed: Callable) -> Button:
	var result := NpcFace.texture_button(UiKit.ui_icon("find_paw"), on_pressed)
	result.name = "FriendsButton"
	result.custom_minimum_size = Vector2(NpcFace.SIZE, NpcFace.SIZE)
	result.size_flags_horizontal = Control.SIZE_SHRINK_END  # a mesma medida e o mesmo canto dos rostos da coluna
	result.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if not GameState.friends_gift_ready().is_empty():
		var mark := Label.new()
		mark.name = "FriendsBadge"
		mark.theme_type_variation = &"BadgeLabel"
		mark.text = "!"
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.position = Vector2(NpcFace.SIZE - 18.0, -6.0)
		result.add_child(mark)
	return result


## O que o próximo coração dá ("Falta 1 presente: Visita a Casa com presente").
static func next_text(id: String) -> String:
	if GameState.friend_hearts(id) >= Database.friends.settings.hearts.size():
		return "Melhor amigo: visita a Casa"
	var left := GameState.friend_gifts_to_heart(id)
	return "%s: %s" % ["Falta 1 presente" if left == 1 else "Faltam %d presentes" % left, GameState.friend_next_heart_text(id)]


## O que o amigo quer agora: ícone do prato + nome (e as estrelas quando pede feito junto).
static func wish_row(id: String, px: int = 14) -> Control:
	var item := GameState.friend_like_item(id)
	var column := UiKit.vbox(2)
	column.name = "FriendWish_" + id
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiKit.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	var icon := UiKit.icon(Database.item_icon(item), 26)
	icon.name = "WishIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := StepCardUi.wood("Quer: " + Database.item_name(item), px, Color(Palette.WOOD_INK, 0.9))
	label.name = "WishName"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var stars := GameState.friend_wish_stars(id)
	if stars > 1:
		var together := UiKit.hbox(6)
		together.name = "WishTogether"
		together.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(together)
		var picture := TextureRect.new()
		picture.name = "WishStars"
		picture.texture = CookPanel.stars_texture(stars, false)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2(44, 16)
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		together.add_child(picture)
		var tag := StepCardUi.wood("Feito junto", px, Palette.WOOD_INK)
		tag.name = "WishTogetherText"
		together.add_child(tag)
	return column


## Dar o presente agora. O coraçãozinho sobe do botão; um coração novo avisa o prêmio (aviso dourado do `GameState`).
static func give(id: String, source: Control = null) -> String:
	var from := source.get_global_rect().get_center() if is_instance_valid(source) else Vector2.ZERO
	var error := GameState.give_friend(id)
	if error != "":
		Events.toast_requested.emit(error)
		return error
	if from != Vector2.ZERO:
		_heart_rise(from)
	return ""


static func _heart_rise(from: Vector2) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var host := tree.root.find_child("Main", true, false) as Control
	if host == null or Motion.reduced:
		return
	var heart := UiKit.icon(UiKit.ui_icon("heart"), 28)
	heart.name = "HeartRise"
	heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heart.z_index = 40
	host.add_child(heart)
	heart.global_position = from - Vector2(14, 14)
	var tween := heart.create_tween().set_parallel()
	tween.tween_property(heart, "position:y", heart.position.y - 70.0, 0.7)
	tween.tween_property(heart, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tween.chain().tween_callback(heart.queue_free)


## Cozinhar o que ele quer: abre o fogão (viajando para a Casa se preciso) já no prato.
static func cook(id: String) -> void:
	var focus := GameState.friend_cook_focus(id)
	if GameState.friend_wish_stars(id) > 1:
		Events.toast_requested.emit("Esse vai no Cozinhar junto: 2 estrelas")
	Places.go({"world": "house", "place": "cookbook:" + focus, "spot": "stove"})


## Botão "Cozinhar" (amarelo) de um amigo.
static func cook_button(id: String, width: float = ACTION_W) -> Button:
	return FrameCard.button("Cozinhar", "yellow", width, "CookFriend_" + id, func() -> void: cook(id))


## Quanto falta para o amigo ganhar de novo ("Volta em 1h 20").
static func wait_text() -> String:
	var minutes := ceili(float(GameState.friend_next_window_seconds()) / 60.0)
	var hours := minutes / 60
	var rest := minutes % 60
	if hours <= 0:
		return "Volta em %d min" % maxi(1, rest)
	return "Volta em %dh" % hours if rest == 0 else "Volta em %dh %d" % [hours, rest]


## O botão da linha: Dar (verde se ainda não há verde), Cozinhar (amarelo) ou, se já ganhou na janela, o tempo.
static func action(id: String, green_free: bool, width: float = ACTION_W, give_name: String = "") -> Control:
	var entry := GameState.friend_state.entry(id)
	var waiting := str(entry.last_window) == GameState.friend_window()
	if waiting or (GameState.friend_gift_ready(id) and id not in GameState.friends_present()):
		var label := StepCardUi.wood(wait_text(), 13, Color(Palette.WOOD_INK, 0.85))
		label.name = "FriendWait_" + id
		label.custom_minimum_size = Vector2(width, 44)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return label
	if GameState.give_friend_error(id) == "":
		var holder: Array[Button] = []
		var button := FrameCard.button("Dar", "green" if green_free else "yellow", width, give_name if give_name != "" else "GiveFriend_" + id, func() -> void: give(id, holder[0]))
		holder.append(button)
		return button
	return cook_button(id, width)


## A tela: uma linha por amigo, na ordem da história.
static func panel() -> Control:
	var live := SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		box.name = "FriendsPanel"
		box.add_theme_constant_override("separation", 8)
		var green_free := true
		for id: String in order():
			if known(id):
				var action_node := _row(box, id, green_free)
				if action_node.name.begins_with("GiveFriend_") and action_node.has_meta("wood_primary"):
					green_free = false
			elif teaser_visible(id):
				_unknown_row(box, id))
	live.set_meta("dynamic_gutter", true)
	live.set_meta("frame_panel", "FriendsScreen")
	live.set_meta("frame_title", "Amigos")
	return live


## Linha de um amigo conhecido. Devolve o nó de ação (para o chamador saber se já usou o botão verde).
static func _row(box: VBoxContainer, id: String, green_free: bool) -> Control:
	var card := MissionUi.card("card", Vector4i(10, 8, 12, 8), "FriendRow_" + id, 10, 76.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(card)
	var tap := BagUi.plain_button(func() -> void:
		open_id = "" if open_id == id else id
		(box as SheetBuilder.LiveBox).refresh())
	tap.name = "FriendTap_" + id
	card.add_child(tap)
	card.move_child(tap, 1)  # entre a moldura e o corpo: os botões da linha ficam por cima
	var column := UiKit.vbox(4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MissionUi.body(card).add_child(column)
	var line := UiKit.hbox(10)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(line)
	var portrait := MissionUi.portrait(face(id), FACE_PX)
	portrait.name = "FriendFace"
	portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(portrait)
	var text := UiKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_label := StepCardUi.wood(str(GameState.friend_def(id).name), 20)
	name_label.name = "FriendName"
	text.add_child(name_label)
	text.add_child(FriendUi._hearts(id, 18))
	line.add_child(text)
	var act := action(id, green_free)
	act.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(act)
	column.add_child(wish_row(id))
	if open_id == id:
		var next := StepCardUi.wood(next_text(id), 13, Color(Palette.WOOD_INK, 0.8))
		next.name = "FriendNext_" + id
		next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(next)
	return act


## Amigo que ainda não conheceu: silhueta "???" e a dica de como conhecer.
static func _unknown_row(box: VBoxContainer, id: String) -> void:
	var card := MissionUi.card("card", Vector4i(10, 8, 12, 8), "FriendRow_" + id, 10, 64.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.set_meta("unknown", true)
	box.add_child(card)
	var line := UiKit.hbox(10)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MissionUi.body(card).add_child(line)
	var portrait := MissionUi.portrait(silhouette(id), FACE_PX)
	portrait.name = "FriendFace"
	(portrait.find_child("Face", true, false) as CanvasItem).modulate = Color(0.12, 0.09, 0.07, 0.62)
	line.add_child(portrait)
	var text := UiKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_label := StepCardUi.wood("???", 20)
	name_label.name = "FriendName"
	text.add_child(name_label)
	var hint := StepCardUi.wood(GameState.friend_hint(id), 14, Color(Palette.WOOD_INK, 0.85))
	hint.name = "FriendHint"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(hint)
	line.add_child(text)
