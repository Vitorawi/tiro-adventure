class_name CardViewer
extends Control
## A carta grande em tela cheia (Fotos do Tiro), refeita na casca v2 (moldura de madeira entre o HUD e as abas, peças `cv_*`
## do `CookV2`). A carta (`PhotoCard`) é desenhada num `SubViewport` (`CardStage`) e mostrada num `TextureRect` (`CardSurface`)
## com o shader `card_tilt` (perspectiva por pixel): arrastar o dedo inclina a carta e o foil dos níveis 3–4 acompanha (`tilt`).
## Soltar volta com uma mola de 0,35 s. Toda regra está no `GameState`; aqui só chamadas.
##
## De cima para baixo: placa com o nome da foto, linha do nível (selo + data) com o botão do varal, a carta grande com a trilha
## das quatro versões ao lado, e dois cartões de ação — Melhorar (sempre sobe um nível, custos à vista) e Tentar a sorte
## (sorteio, chances e preço). Melhorar pede confirmação numa folha com ANTES e DEPOIS; o varal cheio e o "Antes e depois"
## também abrem folhas sobre a parte de baixo.
##
## `CardViewer.open(id, {host})` abre (um só por vez); `close()`, `CardViewer.is_open()`. Nós: `CardTitle`, `CloseViewer`,
## `CardInfo` (`RarityBadge`, `CardWhen`, `FeatureButton`, `CompareButton`), `CardSlot`/`CardSurface`/`CardStage`,
## `CardVersions` (`Version_1..4`), `CardActions` (`UpgradeCard` com `UpgradeButton` ou `Locked_UpgradeButton` e `UpgradeCost`;
## `RerollCard` com `RerollOdds` e `RerollButton` ou `Locked_RerollButton`; `CollectionComplete`) e a folha `CardSheet`
## (`ConfirmUpgrade`, `ConfirmBack`, `FeatureChoice`/`Swap_<id>`, `BeforePhoto`, `SheetBack`).

const SURFACE_MARGIN := 1.3  ## o TextureRect é maior que a carta: folga para o giro e a perspectiva
const RENDER_SCALE := 2.0
const MAX_STAGE := 768
const TILT_RANGE := 0.4  ## fração da largura da carta que o dedo percorre para chegar à inclinação máxima
const SPRING := 0.35
const TAP_SLOP := 10.0
const TILT := preload("res://assets/shaders/card_tilt.gdshader")
const MAX_YAW := 22.0
const MAX_PITCH := 10.0
const REDUCED_YAW := 8.0
const REDUCED_PITCH := 4.0
const FLIP_ANGLE := 84.0
const FLIP_TIME := 0.125
const HEADER_H := 44.0
const GAP := 8.0
const ACTION_MIN := 190.0  ## altura mínima do bloco de cartões de ação
const ACTION_MAX := 214.0
const BTN_H := 44.0
const INK := CookV2.INK
const SOFT := CookV2.INK_SOFT
const NO_TEXT := Color(0, 0, 0, 0)
const LEVEL_COLORS := {1: Color8(176, 148, 112), 2: Color8(235, 170, 40), 3: Color8(70, 170, 80), 4: Color8(150, 90, 210)}
const LEVEL_TEXT := {1: Color8(150, 112, 76), 2: Color8(196, 128, 20), 3: Color8(40, 120, 52), 4: Color8(138, 79, 208)}

static var current: CardViewer

var photo_id := ""
var level := 0  ## versão exibida agora (a escolhida; depois de um sorteio, a nova)
var tilt := Vector2.ZERO
var geo: CookV2.Geo
var _card_px := 240.0
var _stage_px := 0.0  ## tamanho com que o SubViewport da carta foi montado pela última vez
var _stage: SubViewport
var _surface: TextureRect
var _slot: Control
var _content: Control
var _layer: Control
var _info: Control
var _versions: Control
var _actions: Control
var _sheet: Control
var _r_info := Rect2()
var _r_card := Rect2()
var _r_trail := Rect2()
var _r_actions := Rect2()
var _mode := "main"  ## main, upgrade (confirmar), feature (escolher qual sai do varal) ou compare
var _signature := ""
var _layout_key := ""
var _pressing := false
var _moved := false
var _press_pos := Vector2.ZERO
var _spring: Tween
var _flip: Tween
var _material: ShaderMaterial
var _blocked_main: Node
var _world_bar: CanvasItem
var _world_bar_was := false
var revealing := false
var showing_back := false


## Abre a carta de `id`; devolve o visualizador (ou null se a foto não existe ou não há onde pendurar).
static func open(id: String, options: Dictionary = {}) -> CardViewer:
	if not GameState.album.has_photo(id):
		return null
	var host: Node = options.get("host") as Node
	if host == null:
		host = _main()
	if host == null:
		return null
	if is_open():
		current.close()
	var viewer := CardViewer.new()
	viewer.name = "CardViewer"
	viewer.photo_id = id
	viewer.revealing = bool(options.get("reveal", false))
	viewer.showing_back = viewer.revealing
	viewer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewer.z_index = 4  # acima do Álbum (z 4 antes dele na árvore), abaixo do HUD, das abas e das folhas
	viewer.z_as_relative = false
	if not host is Control:  # testes abrem direto na raiz (Window): a carta precisa de um pai Control para se medir
		var holder := Control.new()
		holder.name = "CardViewerHost"
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		host.add_child(holder)
		host = holder
	host.add_child(viewer)
	current = viewer
	viewer._build()
	return viewer


static func is_open() -> bool:
	return current != null and is_instance_valid(current) and not current.is_queued_for_deletion()


static func _main() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	var node := tree.root.get_node_or_null("Main")
	return node if node != null else tree.current_scene


static func _screen() -> Vector2:
	return (Engine.get_main_loop() as SceneTree).root.get_visible_rect().size


func close_pressed() -> void:
	close()


func close() -> void:
	if _spring != null:
		_spring.kill()
	if _flip != null:
		_flip.kill()
	if current == self:
		current = null
	for pair: Array in [[Events.state_changed, _on_state], [Events.photo_rolled, _on_rolled], [Events.world_requested, _on_world_requested], [Events.screen_requested, _on_screen_requested]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])
	if is_instance_valid(_blocked_main):
		_blocked_main.call("set_row2_blocker", "card_viewer", false)
	if is_instance_valid(_world_bar) and _world_bar_was:
		_world_bar.visible = true
	_world_bar = null
	var host := get_parent()
	if host != null and host.resized.is_connected(_apply_layout):
		host.resized.disconnect(_apply_layout)
	var parent := get_parent()
	if parent != null:
		parent.remove_child(self)
		if parent.name == "CardViewerHost":
			parent.queue_free()
	queue_free()  # o SubViewport vai junto: só existe com o visualizador aberto


# --- Montagem -------------------------------------------------------------------------------

func _plain(node_name: String, rect: Rect2) -> Control:
	var node := Control.new()
	node.name = node_name
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## Rótulo da fonte da madeira (12 px no mínimo e nunca encolhe: falta de espaço = mais linhas).
func _txt(parent: Node, value: String, rect: Rect2, px: int, color: Color = INK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, lines: int = 1, node_name: String = "") -> Label:
	var use_px := maxi(px, 12)
	return CookV2.txt(parent, value, rect, use_px, color, align, use_px, lines, NO_TEXT, 0, node_name)


func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	theme = load("res://assets/theme/main_theme.tres") as Theme
	level = GameState.photo_shown_rarity(photo_id)
	_content = _plain("CardContent", Rect2(Vector2.ZERO, size))
	_slot = Control.new()
	_slot.name = "CardSlot"
	_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface = TextureRect.new()
	_surface.name = "CardSurface"
	_surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_surface.stretch_mode = TextureRect.STRETCH_SCALE
	_surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = TILT
	_surface.material = _material
	_slot.add_child(_surface)
	_info = _plain("CardInfo", Rect2())
	_versions = _plain("CardVersions", Rect2())
	_actions = _plain("CardActions", Rect2())
	_content.add_child(_slot)
	_content.add_child(_info)
	_content.add_child(_versions)
	_content.add_child(_actions)
	add_child(_content)
	var host := get_parent() as Control
	if host != null:
		if host.has_method("set_row2_blocker"):
			_blocked_main = host
			host.call("set_row2_blocker", "card_viewer", true)  # a linha 2 do HUD dá lugar à carta
		_world_bar = host.find_child("WorldBar", true, false) as CanvasItem
		if _world_bar != null:
			_world_bar_was = _world_bar.visible
			_world_bar.visible = false
		host.resized.connect(_apply_layout)
	_apply_layout()
	Events.state_changed.connect(_on_state)
	Events.photo_rolled.connect(_on_rolled)
	Events.world_requested.connect(_on_world_requested)
	Events.screen_requested.connect(_on_screen_requested)
	get_viewport().size_changed.connect(_apply_layout)


## Refaz a moldura e as medidas só quando a geometria da tela muda.
func _apply_layout() -> void:
	var host := get_parent() as Control
	if host == null or not is_inside_tree():
		return
	var g := CookV2.shell_geo(host)
	if g.key == _layout_key:
		return
	_layout_key = g.key
	geo = g
	size = host.size
	_content.size = size
	if is_instance_valid(_layer):
		remove_child(_layer)
		_layer.queue_free()
	_layer = _plain("CardFrame", Rect2(Vector2.ZERO, size))
	add_child(_layer)
	move_child(_layer, 0)
	CookV2.build_frame(_layer, g, "")
	var title := str(Database.photo(photo_id).get("title", ""))
	var plaque_y := g.fy + 45.0 * g.kf
	var plate := CookV2.txt(_layer, title, Rect2(g.w / 2.0 - 70.0, plaque_y - 18.0, 140.0, 36.0), 18, CookV2.PLAQUE_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 12, 2, CookV2.PLAQUE_OUTLINE, 2, "CardTitle")
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backdrop := _layer.get_node("Backdrop") as Control
	backdrop.gui_input.connect(func(event: InputEvent) -> void: _on_frame_input(event, backdrop.position))
	var close_button := CookV2.build_close(_layer, g, close_pressed)
	close_button.name = "CloseViewer"
	_metrics()
	_slot.position = _r_card.position
	_slot.custom_minimum_size = Vector2(_card_px, _card_px)
	_slot.size = Vector2(_card_px, _card_px)
	var surface := _card_px * SURFACE_MARGIN
	_surface.size = Vector2(surface, surface)
	_surface.position = Vector2(_card_px - surface, _card_px - surface) / 2.0
	_surface.pivot_offset = _surface.size / 2.0
	_material.set_shader_parameter("tilt", tilt)
	_material.set_shader_parameter("spin", 0.0)
	_material.set_shader_parameter("card_px", _card_px)
	_material.set_shader_parameter("surface_px", Vector2(surface, surface))
	_apply_motion_limits()
	for pair: Array in [[_info, _r_info], [_versions, _r_trail], [_actions, _r_actions]]:
		(pair[0] as Control).position = (pair[1] as Rect2).position
		(pair[0] as Control).size = (pair[1] as Rect2).size
	if _stage == null or not is_equal_approx(_stage_px, _card_px):  # só redesenha se o tamanho mudou
		_stage_px = _card_px
		_build_stage()
	_refresh(true)


## Retângulos de cada bloco: linha do nível, carta + trilha das versões, cartões de ação.
func _metrics() -> void:
	var g := geo
	var left := g.ix0 - 3.0
	var width := g.iw + 6.0
	var top := g.cream_top + 6.0
	var bottom := g.cream_bot - 6.0
	var trail_w := maxf(68.0, ceilf(CookPanel.text_width("Holográfica", 12)) + 6.0)
	var cap := width - trail_w - 6.0
	var room := bottom - top - HEADER_H - 2.0 * GAP - ACTION_MIN
	_card_px = clampf(minf(cap, room), 150.0, 460.0)
	var row_w := _card_px + 6.0 + trail_w
	var row_x := left + (width - row_w) / 2.0
	var row_y := top + HEADER_H + GAP
	_r_info = Rect2(g.ix0 + 3.0, top, g.iw - 6.0, HEADER_H)
	_r_card = Rect2(row_x, row_y, _card_px, _card_px)
	_r_trail = Rect2(row_x + _card_px + 6.0, row_y, trail_w, _card_px)
	var actions_top := row_y + _card_px + GAP
	var actions_h := minf(bottom - actions_top, ACTION_MAX)
	_r_actions = Rect2(g.ix0, actions_top + (bottom - actions_top - actions_h) / 2.0, g.iw, actions_h)


func _apply_motion_limits() -> void:
	_material.set_shader_parameter("max_yaw", REDUCED_YAW if Motion.reduced else MAX_YAW)
	_material.set_shader_parameter("max_pitch", REDUCED_PITCH if Motion.reduced else MAX_PITCH)


## (Re)desenha a carta da versão exibida no SubViewport.
func _build_stage() -> void:
	if _stage != null:
		remove_child(_stage)
		_stage.queue_free()
	var px := mini(int(round(_card_px * RENDER_SCALE)), MAX_STAGE)
	_stage = SubViewport.new()
	_stage.name = "CardStage"
	_stage.size = Vector2i(px, px)
	_stage.transparent_bg = true
	_stage.gui_disable_input = true
	_stage.disable_3d = true
	_stage.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	add_child(_stage)
	var card := PhotoCard.make(photo_id, float(px), {"level": level, "effects": true, "thumb": false, "tilt": tilt})
	card.theme = theme
	_stage.add_child(card)
	if showing_back:
		card.hide()
		var back := TextureRect.new()
		back.name = "CardBack"
		back.texture = load("res://assets/sprites/ui/album/card_back.png")
		back.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		back.size = Vector2(px, px)
		_stage.add_child(back)
	_surface.texture = _stage.get_texture()
	_sync_foil()


func _foil_material() -> ShaderMaterial:
	if _stage == null:
		return null
	var foil := _stage.find_child("CardFoil", true, false) as Control
	return foil.material as ShaderMaterial if foil != null else null


## O foil do nível 3–4 anima sozinho (TIME): o SubViewport desenha sempre. Nos outros casos, só quando algo muda.
func _animated() -> bool:
	return _foil_material() != null and not Motion.reduced


func _sync_foil() -> void:
	var foil := _foil_material()
	if foil != null:
		foil.set_shader_parameter("tilt", tilt)
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _animated() else SubViewport.UPDATE_ONCE


# --- Inclinação -----------------------------------------------------------------------------

func surface_material() -> ShaderMaterial:
	return _material


## Retângulo da carta na tela (coordenadas deste Control).
func card_rect() -> Rect2:
	return Rect2(_slot.global_position - global_position, _slot.size)


func _set_tilt(value: Vector2) -> void:
	tilt = value
	_material.set_shader_parameter("tilt", tilt)
	_sync_foil()


func _set_spin(degrees: float) -> void:
	_material.set_shader_parameter("spin", degrees)
	if _stage != null and not _animated():
		_stage.render_target_update_mode = SubViewport.UPDATE_ONCE


func touch_down(pos: Vector2) -> void:
	if revealing: return
	_pressing = card_rect().has_point(pos)
	_moved = false
	_press_pos = pos
	if _pressing and _spring != null:
		_spring.kill()


func touch_move(pos: Vector2) -> void:
	if not _pressing:
		return
	var delta := pos - _press_pos
	if not _moved and delta.length() < TAP_SLOP:
		return
	_moved = true
	_set_tilt(Vector2(clampf(delta.x / (_card_px * TILT_RANGE), -1.0, 1.0), clampf(delta.y / (_card_px * TILT_RANGE), -1.0, 1.0)))


func touch_up(pos: Vector2) -> void:
	if revealing: return
	var was_pressing := _pressing
	_pressing = false
	if was_pressing:
		if _moved:
			_release_tilt()
		return
	# Toque fora da moldura (e fora dos controles, que consomem o próprio toque): fecha.
	if (pos - _press_pos).length() < TAP_SLOP and _outside_frame(pos):
		close()


## O creme da moldura nunca fecha a carta por um toque perdido: só o que está fora dela.
func _outside_frame(pos: Vector2) -> bool:
	if geo == null:
		return true
	var kf := geo.kf
	var frame := Rect2(4.0, geo.fy + 4.0 * kf, geo.w - 8.0, geo.frame_bottom - geo.fy - 4.0 * kf)
	return not frame.has_point(pos)


func _release_tilt() -> void:
	if _spring != null:
		_spring.kill()
	if Motion.reduced or tilt == Vector2.ZERO:
		_set_tilt(Vector2.ZERO)
		return
	_spring = create_tween()
	_spring.tween_method(_set_tilt, tilt, Vector2.ZERO, SPRING).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_frame_input(event: InputEvent, origin: Vector2) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var pos := (event as InputEventMouseButton).position + origin
		if (event as InputEventMouseButton).pressed:
			touch_down(pos)
		else:
			touch_up(pos)
	elif event is InputEventMouseMotion:
		touch_move((event as InputEventMouseMotion).position + origin)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if (event as InputEventMouseButton).pressed:
			touch_down((event as InputEventMouseButton).position)
		else:
			touch_up((event as InputEventMouseButton).position)
		accept_event()
	elif event is InputEventMouseMotion:
		touch_move((event as InputEventMouseMotion).position)
		accept_event()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		var sheet := _main().get_node_or_null("Sheet") if _main() != null else null
		if sheet != null and sheet.has_method("is_open") and bool(sheet.call("is_open")):
			return  # a ajuda do material está por cima: Escape pertence à folha
		get_viewport().set_input_as_handled()
		if _mode != "main":
			_set_mode("main")
		else:
			close()


func _on_world_requested(_world: String, _place: String) -> void:
	close()


func _on_screen_requested(_screen: StringName) -> void:
	close()


# --- Versões, informações e ações -------------------------------------------------------------

func _on_state() -> void:
	if revealing: return
	if not GameState.album.has_photo(photo_id):
		return
	_refresh(false)


func _make_signature() -> String:
	var up := GameState.upgrade_cost(photo_id)
	var parts: Array = [GameState.photo_variants(photo_id), GameState.photo_rarity(photo_id), level, _mode, GameState.coins,
		GameState.reroll_photo_error(photo_id), GameState.reroll_cost(photo_id), GameState.upgrade_photo_error(photo_id), up,
		GameState.album.featured, GameState.featured_photos()]
	for item: String in up.get("items", {}):
		parts.append(GameState.inventory.count(item))
	return str(parts)


func _refresh(force: bool) -> void:
	if geo == null:
		return
	var key := _make_signature()
	if not force and key == _signature:
		return
	_signature = key
	if _mode == "upgrade" and GameState.upgrade_photo_error(photo_id) != "" and not revealing:
		_mode = "main"  # perdeu o material com a folha aberta: volta
	_build_info()
	_build_versions()
	_build_actions()
	_build_sheet()


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _clear_actions() -> void:
	_clear(_actions)


## Botão liso do tamanho de `rect` (o desenho vai em filhos): é um `Button` de verdade, com o toque mínimo do `UiKit`.
func _btn(parent: Control, node_name: String, rect: Rect2, action: Callable) -> Button:
	var button := BagUi.plain_button(action)
	button.name = node_name
	button.custom_minimum_size = rect.size
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	button.set_deferred("size", rect.size)
	return button


func _icon(parent: Control, texture: Texture2D, center: Vector2, size_px: float, node_name: String = "") -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var native := texture.get_width() if texture != null else 32
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if native <= 32 else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size = Vector2(size_px, size_px)
	icon.position = center - icon.size / 2.0
	if node_name != "":
		icon.name = node_name
	parent.add_child(icon)
	return icon


## Selo + nome do nível. Nó `RarityBadge` (meta `level`) com `BadgeSeal` e `BadgeName`.
func _level_badge(value: int, px: int = 22, color: Color = Color(0, 0, 0, 0)) -> Control:
	var name_text := str(PhotoCard.LEVEL_NAMES.get(value, ""))
	var text_w := CookPanel.text_width(name_text, 14) + 4.0
	var box := _plain("RarityBadge", Rect2(0, 0, px + 4.0 + text_w, px))
	box.set_meta("level", value)
	if value >= 1:
		var seal := _icon(box, load("%sseal_%d.png" % [PhotoCard.FRAMES_DIR, value]) as Texture2D, Vector2(px / 2.0, px / 2.0), float(px), "BadgeSeal")
		seal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var tint: Color = color if color.a > 0.0 else (LEVEL_TEXT.get(value, INK) as Color)
	var label := _txt(box, name_text, Rect2(px + 4.0, 0, text_w, px), 14, tint, HORIZONTAL_ALIGNMENT_LEFT, 1, "BadgeName")
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return box


func _phase_name(info: Dictionary) -> String:
	for phase: Dictionary in Database.growth.phases:
		if str(phase.id) == str(info.get("phase", "")):
			return str(phase.name)
	return ""


func _build_info() -> void:
	_clear(_info)
	if revealing:
		return
	var info := GameState.photo_info(photo_id)
	var width := _r_info.size.x
	var badge := _level_badge(level, 22)
	badge.position = Vector2(0, 2)
	_info.add_child(badge)
	# Só o dia (sem a hora): a linha cabe ao lado do botão do varal.
	var day := PhotoCard.date_text(float(info.get("at", 0.0))).get_slice(",", 0)
	var when := "%s · %s" % [day, _phase_name(info)]
	var buttons_w := 112.0
	var compare := str(Database.photo(photo_id).get("photo", {}).get("compare", ""))
	var has_compare := compare != "" and GameState.album.has_photo(compare)
	if has_compare:
		buttons_w += 48.0
	var line := _txt(_info, when, Rect2(0, 26, width - buttons_w - 4.0, 16), 12, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 1, "CardWhen")
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Varal: botão pequeno com o coração + "Pôr no varal"/"No varal".
	var featured: bool = photo_id in GameState.album.featured
	var caption := "No varal" if featured else "Pôr no varal"
	var feature := _btn(_info, "FeatureButton", Rect2(width - 112.0, 0, 112.0, BTN_H), _toggle_feature)
	CookV2.box(feature, "button_yellow" if not featured else "pill_gold", Rect2(Vector2(0, 4), Vector2(112.0, 36.0)), 57 if not featured else 38, 36.0 / 111.0 if not featured else 36.0 / 77.0, "Art")
	var heart := CookV2.heart_texture()
	CookV2.picture(feature, heart, Vector2(20, BTN_H / 2.0), Vector2(18, 18.0 * heart.get_height() / heart.get_width()), "Icon", 1.0 if featured else 0.5)
	_txt(feature, caption, Rect2(32, 4, 76, 36), 12, INK, HORIZONTAL_ALIGNMENT_LEFT, 1, "Text")
	if has_compare:
		var compare_button := _btn(_info, "CompareButton", Rect2(width - 112.0 - 48.0, 0, 44.0, BTN_H), _set_mode.bind("compare"))
		CookV2.contained(compare_button, "tab", Vector2(22, 22), 38.0, "Art")
		_icon(compare_button, UiKit.ctl_icon("back"), Vector2(15, 22), 12.0, "CompareBack")
		_icon(compare_button, UiKit.ctl_icon("chev"), Vector2(29, 22), 12.0, "CompareNext")


func _build_versions() -> void:
	_clear(_versions)
	if revealing:
		return
	var owned := GameState.photo_variants(photo_id)
	var cell_h := _r_trail.size.y / 4.0
	var thumb := minf(44.0, cell_h - 18.0)
	var center_x := _r_trail.size.x / 2.0
	var line := ColorRect.new()
	line.name = "TrailLine"
	line.color = CookV2.LINE
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.position = Vector2(center_x - 1.5, cell_h / 2.0 + 2.0)
	line.size = Vector2(3.0, cell_h * 3.0)
	_versions.add_child(line)
	for version in [1, 2, 3, 4]:
		var cell := _version_tile(version, version in owned, Rect2(0, (version - 1) * cell_h, _r_trail.size.x, cell_h), thumb)
		_versions.add_child(cell)


func _version_tile(version: int, owned: bool, rect: Rect2, thumb: float) -> Control:
	var button := BagUi.plain_button(_tap_version.bind(version, owned))
	button.name = "Version_%d" % version
	button.custom_minimum_size = rect.size
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	button.set_meta("owned", owned)
	var cx := rect.size.x / 2.0
	var card := PhotoCard.make(photo_id, thumb - 6.0, {"level": version, "effects": false, "thumb": true})
	card.position = Vector2(cx - (thumb - 6.0) / 2.0, 3.0)
	if not owned:
		card.modulate = Color(0.22, 0.2, 0.2, 1.0)  # escura: a versão que ainda falta
	button.add_child(card)
	if not owned:
		var lock := CookV2.file_texture(HomeUi.DIR + "farm_lock.png")
		CookV2.picture(button, lock, Vector2(cx, 3.0 + (thumb - 6.0) / 2.0), Vector2(20, 20.0 * lock.get_height() / lock.get_width()), "VersionLock")
	if version == level:
		var ring := Panel.new()
		ring.name = "Selected"
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0, 0, 0, 0)
		style.border_color = Palette.HONEY
		style.set_border_width_all(3)
		style.set_corner_radius_all(9)
		ring.add_theme_stylebox_override("panel", style)
		ring.position = Vector2(cx - thumb / 2.0, 0)
		ring.size = Vector2(thumb, thumb)
		button.add_child(ring)
	var label := _txt(button, str(PhotoCard.LEVEL_NAMES.get(version, "")), Rect2(0, thumb + 1.0, rect.size.x, 16), 12, INK if owned else SOFT, HORIZONTAL_ALIGNMENT_CENTER, 1, "VersionName")
	label.set_meta("version", version)
	return button


func _tap_version(version: int, owned: bool) -> void:
	if not owned:
		Events.toast_requested.emit("Tente a sorte ou melhore para conseguir")
		return
	var error := GameState.set_photo_variant(photo_id, version)
	if error != "":
		Events.toast_requested.emit(error)
		return
	flip_to(version)


## Troca a versão exibida com um giro rápido (sem giro em "Menos animação").
func flip_to(version: int) -> void:
	if version == level:
		return
	if _flip != null:
		_flip.kill()
	if Motion.reduced:
		level = version
		_set_spin(0.0)
		_build_stage()
		_refresh(true)
		return
	_flip = create_tween()
	_flip.tween_method(_set_spin, 0.0, FLIP_ANGLE, FLIP_TIME).set_ease(Tween.EASE_IN)
	_flip.tween_callback(func() -> void:
		level = version
		_build_stage()
		_refresh(true))
	_flip.tween_method(_set_spin, -FLIP_ANGLE, 0.0, FLIP_TIME).set_ease(Tween.EASE_OUT)
	_flip.tween_callback(func() -> void: Motion.bounce(_surface))


## Resultado de Tentar a sorte / Melhorar: versão nova vira a exibida; repetida só avisa.
func _on_rolled(id: String, result: Dictionary) -> void:
	if id != photo_id:
		return
	_mode = "main"
	CardReveal.play_result(id, result)


# --- Cartões de ação -----------------------------------------------------------------------------

func _build_actions() -> void:
	_clear(_actions)
	if revealing:
		return
	var width := _r_actions.size.x
	var height := _r_actions.size.y
	if GameState.photo_styles_complete(photo_id):
		var done := _plain("CollectionComplete", Rect2(0, (height - 64.0) / 2.0, width, 64.0))
		_actions.add_child(done)
		CookV2.box(done, "card_on", Rect2(Vector2.ZERO, done.size), 40, 0.30, "Art")
		CookV2.contained(done, "check", Vector2(34, 32), 30.0, "Medal")
		_txt(done, "Coleção completa!", Rect2(60, 0, width - 72.0, 64), 17, INK, HORIZONTAL_ALIGNMENT_LEFT, 1, "Text")
		return
	var card_w := (width - GAP) / 2.0
	_upgrade_card(Rect2(0, 0, card_w, height))
	_reroll_card(Rect2(card_w + GAP, 0, card_w, height))


func _card_base(node_name: String, rect: Rect2, piece: String) -> Control:
	var card := _plain(node_name, rect)
	_actions.add_child(card)
	CookV2.box(card, piece, Rect2(Vector2.ZERO, rect.size), 40, 0.30, "Art")
	return card


## Botão verde (um por tela de ação) e amarelo; o texto da fonte da madeira; `icon` opcional à esquerda.
func _art_button(parent: Control, node_name: String, rect: Rect2, piece: String, caption: String, action: Callable, icon: Texture2D = null) -> Button:
	var button := _btn(parent, node_name, rect, action)
	var green := piece == "button_green"
	if green:
		button.set_meta("wood_primary", true)  # convenção do projeto: o botão verde da tela (um por vez)
	CookV2.box(button, piece, Rect2(Vector2.ZERO, rect.size), 57, rect.size.y / 111.0, "Art")
	var left := 10.0
	if icon != null:
		_icon(button, icon, Vector2(22, rect.size.y / 2.0), 16.0, "Icon")
		left = 36.0
	var outline := CookV2.GREEN_OUTLINE if green else NO_TEXT
	var label := CookV2.txt(button, caption, Rect2(left, 0, rect.size.x - left - 8.0, rect.size.y), 14, CookV2.WHITE if green else INK, HORIZONTAL_ALIGNMENT_CENTER, 14, 1, outline, 2 if green else 0, "Text")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return button


## Botão bloqueado de madeira: peça apagada com o ícone do que falta (`LockRequirement`) e o motivo; o toque explica (não é `disabled`).
func _locked_button(parent: Control, node_name: String, rect: Rect2, reason: String, icon: Texture2D, action: Callable) -> Button:
	var button := _btn(parent, node_name, rect, action)
	button.set_meta("reason", reason)
	CookV2.box(button, "button_locked", Rect2(Vector2.ZERO, rect.size), 70, rect.size.y / 141.0, "Art")
	var lock_icon: Texture2D = icon if icon != null else CookV2.file_texture(HomeUi.DIR + "farm_lock.png")
	var holder := _icon(button, lock_icon, Vector2(22, rect.size.y / 2.0), 16.0, "LockRequirement")
	if icon == null:  # sem material a mostrar: o cadeado faz o papel do ícone
		holder.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var left := 36.0
	var label := CookV2.txt(button, reason, Rect2(left, 0, rect.size.x - left - 6.0, rect.size.y), 13, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 12, 1, NO_TEXT, 0, "Text")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return button


## Custo pequeno: pílula verde (tem) ou laranja (falta) com o ícone e "tem/precisa". Toque abre o "Como fazer" do material.
func _cost_cell(parent: Control, node_name: String, texture: Texture2D, text: String, ok: bool, rect: Rect2, _help_item: String) -> Control:
	var cell := _plain(node_name, rect)  # só informa: o botão de baixo abre o "Como fazer" do que falta
	parent.add_child(cell)
	CookV2.box(cell, "pill_ok" if ok else "pill_missing", Rect2(Vector2.ZERO, rect.size), 34, rect.size.y / 79.0, "Art")
	cell.set_meta("ok", ok)
	_icon(cell, texture, Vector2(17, rect.size.y / 2.0), 16.0, "Icon")
	var label := CookV2.txt(cell, text, Rect2(28, 0, rect.size.x - 32.0, rect.size.y), 12, CookV2.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, NO_TEXT, 0, "Count")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cell


func _no_action() -> void:
	pass


func _upgrade_card(rect: Rect2) -> void:
	var cost := GameState.upgrade_cost(photo_id)
	if cost.is_empty():
		return
	var target := int(cost.level)
	var error := GameState.upgrade_photo_error(photo_id)
	var card := _card_base("UpgradeCard", rect, "card_on" if error == "" else "card")
	var w := rect.size.x
	_txt(card, "Melhorar", Rect2(10, 6, w - 20.0, 18), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, 1, "UpgradeTitle")
	# Do nível atual ao seguinte: dois selos e o nome do novo nível.
	var row := _plain("UpgradeLevels", Rect2(10, 26, w - 20.0, 22))
	card.add_child(row)
	_icon(row, load("%sseal_%d.png" % [PhotoCard.FRAMES_DIR, target]) as Texture2D, Vector2(11, 11), 22.0, "Seal_%d" % target).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var target_name := str(PhotoCard.LEVEL_NAMES.get(target, ""))
	_txt(row, target_name, Rect2(28, 0, w - 20.0 - 28.0, 22), 14, LEVEL_TEXT.get(target, INK), HORIZONTAL_ALIGNMENT_LEFT, 1, "UpgradeTarget")
	_txt(card, "Sempre sobe um nível", Rect2(10, 50, w - 20.0, 16), 12, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 1, "UpgradeNote")
	# Custos: moedas e materiais em pílulas, duas por linha.
	var costs := _plain("UpgradeCost", Rect2(10, 70, w - 20.0, 64))
	card.add_child(costs)
	var cells: Array[Dictionary] = []
	var missing_item := ""
	if int(cost.coins) > 0:
		cells.append({"name": "Cost_coins", "icon": UiKit.ui_icon("coin"), "text": str(cost.coins), "ok": GameState.coins >= int(cost.coins), "item": ""})
	for item: String in cost.items:
		var need := int(cost.items[item])
		var have := GameState.inventory.count(item)
		if have < need and missing_item == "":
			missing_item = item
		cells.append({"name": "Cost_" + item, "icon": Database.item_icon(item), "text": "%d/%d" % [have, need], "ok": have >= need, "item": item})
	var cell_w := (w - 20.0 - 6.0) / 2.0
	for i in cells.size():
		var data: Dictionary = cells[i]
		_cost_cell(costs, str(data.name), data.icon as Texture2D, str(data.text), bool(data.ok), Rect2((i % 2) * (cell_w + 6.0), (i / 2) * 32.0, cell_w, 28.0), str(data.item))
	var button_rect := Rect2(8, rect.size.y - BTN_H - 8.0, w - 16.0, BTN_H)
	if error == "":
		_art_button(card, "UpgradeButton", button_rect, "button_green", "Melhorar", _ask_upgrade)
	else:
		var text := error
		var icon: Texture2D = null
		var on_tap := Callable()
		var avail := button_rect.size.x - 42.0
		if missing_item != "":
			var short := "Falta %d" % (int(cost.items[missing_item]) - GameState.inventory.count(missing_item))
			text = "%s %s" % [short, Database.item_name(missing_item)]
			if CookPanel.text_width(text, 13) > avail:
				text = short
			icon = Database.item_icon(missing_item)
			on_tap = _help_for.bind(missing_item)
		elif GameState.coins < int(cost.coins):
			text = "Faltam %d" % (int(cost.coins) - GameState.coins)
			icon = UiKit.ui_icon("coin")
		if on_tap.is_valid():
			_locked_button(card, "Locked_UpgradeButton", button_rect, text, icon, on_tap)
		else:
			_locked_button(card, "Locked_UpgradeButton", button_rect, text, icon, func() -> void: Events.toast_requested.emit(error))


## Chances de cada versão (leitura do `album.json → cards`, com a tabela da seção ou da foto), em %.
func _odds() -> Array[Dictionary]:
	var data: Dictionary = Database.album.get("cards", {})
	var photo := Database.photo(photo_id)
	var table: Dictionary = photo.get("rarity_weights", data.get("section_weights", {}).get(str(photo.get("section", "")), {}))
	var rows: Array[Dictionary] = []
	var total := 0.0
	for def: Dictionary in data.get("levels", []):
		var weight := float(table.get(str(int(def.level)), def.get("weight", 1)))
		rows.append({"level": int(def.level), "weight": weight})
		total += weight
	var sum := 0
	var biggest := 0
	for i in rows.size():
		rows[i]["pct"] = int(round(float(rows[i].weight) / maxf(total, 0.001) * 100.0))
		sum += int(rows[i].pct)
		if float(rows[i].weight) > float(rows[biggest].weight):
			biggest = i
	if not rows.is_empty():
		rows[biggest]["pct"] = int(rows[biggest].pct) + 100 - sum
	return rows


func _reroll_card(rect: Rect2) -> void:
	var error := GameState.reroll_photo_error(photo_id)
	var cost := int(GameState.reroll_cost(photo_id).coins)
	var free: bool = GameState._tutorial_level(photo_id, "reroll") > 0
	var card := _card_base("RerollCard", rect, "card")
	var w := rect.size.x
	_txt(card, "Tentar a sorte", Rect2(10, 6, w - 20.0, 18), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, 1, "RerollTitle")
	var note := _txt(card, "Sorteia uma versão. Pode vir melhor!", Rect2(10, 26, w - 20.0, 42), 12, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 3, "RerollNote")
	note.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	# Barra segmentada com as chances (cores dos níveis) e a legenda: selo + porcentagem.
	var odds := _odds()
	var bar := Panel.new()
	bar.name = "RerollOdds"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.position = Vector2(10, 70)
	bar.size = Vector2(w - 20.0, 12)
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(1, 1, 1, 0.5)
	frame.border_color = CookV2.LINE
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("panel", frame)
	bar.clip_contents = true
	card.add_child(bar)
	var x := 1.0
	var inner := bar.size.x - 2.0
	for entry: Dictionary in odds:
		var part := ColorRect.new()
		part.name = "Odds_%d" % int(entry.level)
		part.color = LEVEL_COLORS.get(int(entry.level), SOFT)
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var part_w := inner * float(entry.pct) / 100.0
		part.position = Vector2(x, 1)
		part.size = Vector2(part_w, bar.size.y - 2.0)
		part.set_meta("pct", int(entry.pct))
		bar.add_child(part)
		x += part_w
	var legend := _plain("RerollLegend", Rect2(10, 86, w - 20.0, 34))
	card.add_child(legend)
	var cell := (w - 20.0) / 2.0
	for i in odds.size():
		var entry: Dictionary = odds[i]
		var cx := (i % 2) * cell
		var cy := (i / 2) * 17.0
		var seal := _icon(legend, load("%sseal_%d.png" % [PhotoCard.FRAMES_DIR, int(entry.level)]) as Texture2D, Vector2(cx + 8.0, cy + 8.5), 16.0, "OddsSeal_%d" % int(entry.level))
		seal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var label := _txt(legend, "%s %d%%" % [PhotoCard.LEVEL_NAMES.get(int(entry.level), ""), int(entry.pct)] if cell >= 100.0 else "%d%%" % int(entry.pct), Rect2(cx + 19.0, cy, cell - 19.0, 17), 12, LEVEL_TEXT.get(int(entry.level), INK), HORIZONTAL_ALIGNMENT_LEFT, 1, "OddsText_%d" % int(entry.level))
		label.set_meta("pct", int(entry.pct))
	var button_rect := Rect2(8, rect.size.y - BTN_H - 8.0, w - 16.0, BTN_H)
	if error == "":
		var caption := "Tentar · grátis" if free else "Tentar · %d" % cost
		_art_button(card, "RerollButton", button_rect, "button_yellow", caption, _reroll, UiKit.ui_icon("coin") if not free else null)
	else:
		var text := error
		var icon: Texture2D = null
		if GameState.coins < cost:
			text = "Faltam %d" % maxi(cost - GameState.coins, 1)
			icon = UiKit.ui_icon("coin")
		_locked_button(card, "Locked_RerollButton", button_rect, text, icon, func() -> void: Events.toast_requested.emit("Faltam %d moedas" % maxi(cost - GameState.coins, 1) if GameState.coins < cost else error))


func _reroll() -> void:
	var error := GameState.reroll_photo(photo_id)
	if error != "":
		Events.toast_requested.emit(error)


## Abre o "Como fazer" do material por cima do visualizador (a folha de ajuda é mais alta que ele).
func _help_for(item: String) -> void:
	TaskHelp.open("item", item)


## Melhorar pede confirmação (ANTES e DEPOIS) — a não ser no passo grátis da aula, que já é o presente.
func _ask_upgrade() -> void:
	if GameState._tutorial_level(photo_id, "upgrade") > 0:
		_upgrade()
		return
	_set_mode("upgrade")


func _upgrade() -> void:
	var error := GameState.upgrade_photo(photo_id)
	if error != "":
		Events.toast_requested.emit(error)
	_mode = "main"


func _toggle_feature() -> void:
	if photo_id in GameState.album.featured:
		GameState.unfeature_photo(photo_id)
		_refresh(true)
		return
	var error := GameState.feature_photo_error(photo_id)
	if error == "":
		GameState.feature_photo(photo_id)
		Events.toast_requested.emit("Ela foi para o varal")
		_refresh(true)
	elif error == "Escolha qual sai":
		_set_mode("feature")
	else:
		Events.toast_requested.emit(error)


func _set_mode(mode: String) -> void:
	_mode = mode
	_refresh(true)


# --- Folhas sobre a parte de baixo ---------------------------------------------------------------

func _build_sheet() -> void:
	if is_instance_valid(_sheet):
		var old := _sheet
		_sheet = null
		if old.get_parent() != null:
			old.get_parent().remove_child(old)
		old.queue_free()
	if _mode == "main" or revealing or geo == null:
		return
	var g := geo
	var heights := {"upgrade": 300.0, "feature": 216.0, "compare": 212.0}
	var sheet_h := float(heights.get(_mode, 220.0))
	var top := g.cream_top + 6.0 + HEADER_H
	var bottom := g.cream_bot - 4.0
	sheet_h = minf(sheet_h, bottom - top)
	var holder := _plain("CardSheet", Rect2(0, 0, size.x, size.y))
	holder.set_meta("kind", _mode)
	add_child(holder)
	_sheet = holder
	var dim := ColorRect.new()
	dim.name = "SheetDim"
	dim.color = Color8(60, 30, 10, 90)
	dim.position = Vector2(0, g.fy)
	dim.size = Vector2(g.w, g.cream_bot + 3.0 - g.fy)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.on_tap(dim, _set_mode.bind("main"))
	holder.add_child(dim)
	var plank_rect := Rect2(g.ix0 - 3.0, bottom - sheet_h, g.iw + 6.0, sheet_h)
	var plank := _plain("SheetPlank", plank_rect)
	plank.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.add_child(plank)
	CookV2.box(plank, "plank", Rect2(Vector2.ZERO, plank_rect.size), 48, CookV2.Geo.PLANK_K, "Panel")
	var x0 := CookV2.Geo.P_IN
	var x1 := plank_rect.size.x - CookV2.Geo.P_IN
	var y0 := CookV2.Geo.P_IN
	var y1 := plank_rect.size.y - CookV2.Geo.P_IN
	match _mode:
		"upgrade":
			_confirm_sheet(plank, x0, x1, y0, y1)
		"feature":
			_feature_sheet(plank, x0, x1, y0, y1)
		_:
			_compare_sheet(plank, x0, x1, y0, y1)
	var close_rect := Rect2(x1 - 28.0, y0 + 1.0, 28.0, 28.0)
	var close_node := CookV2.button(plank, "SheetClose", close_rect, _set_mode.bind("main"))
	CookV2.contained(close_node, "close", close_rect.size / 2.0, 28.0, "Art")


func _sheet_title(sheet: Control, value: String, x0: float, x1: float, y0: float) -> void:
	_txt(sheet, value, Rect2(x0, y0, x1 - x0 - 34.0, 24), 15, INK, HORIZONTAL_ALIGNMENT_LEFT, 1, "SheetTitle")


## Uma foto pequena com o selo e o nome do nível embaixo. Devolve o holder (nome `<name>`).
func _mini_photo(parent: Control, id: String, version: int, center_x: float, y: float, px: float, node_name: String) -> Control:
	var holder := _plain(node_name, Rect2(center_x - px / 2.0 - 10.0, y, px + 20.0, px + 22.0))
	parent.add_child(holder)
	var card := PhotoCard.make(id, px, {"level": version, "effects": false, "thumb": true})
	card.position = Vector2(10, 0)
	holder.add_child(card)
	if version >= 1:
		var badge := _level_badge(version, 16, LEVEL_TEXT.get(version, INK))
		badge.position = Vector2((holder.size.x - badge.size.x) / 2.0, px + 4.0)
		holder.add_child(badge)
	return holder


func _confirm_sheet(sheet: Control, x0: float, x1: float, y0: float, y1: float) -> void:
	var cost := GameState.upgrade_cost(photo_id)
	if cost.is_empty():
		return
	_sheet_title(sheet, "Melhorar foto", x0, x1, y0)
	var mid := (x0 + x1) / 2.0
	var from := GameState.photo_rarity(photo_id)
	var target := int(cost.level)
	var photo_y := y0 + 30.0
	_mini_photo(sheet, photo_id, from, mid - 62.0, photo_y, 92.0, "BeforePhoto")
	_mini_photo(sheet, photo_id, target, mid + 62.0, photo_y, 92.0, "AfterPhoto")
	CookV2.contained(sheet, "arrow", Vector2(mid, photo_y + 46.0), 22.0, "Arrow")
	# Custos (iguais aos da tábua do fogão: ícone e pílula tem/precisa).
	var entries: Array[Dictionary] = []
	if int(cost.coins) > 0:
		entries.append({"name": "Pay_coins", "texture": UiKit.ui_icon("coin"), "have": GameState.coins, "need": int(cost.coins), "item": ""})
	for item: String in cost.items:
		entries.append({"name": "Pay_" + item, "texture": Database.item_icon(item), "have": GameState.inventory.count(item), "need": int(cost.items[item]), "item": item})
	var cell := 58.0
	var gap := 6.0
	var row_w := entries.size() * cell + (entries.size() - 1) * gap
	var cost_y := photo_y + 92.0 + 24.0 + 8.0
	for i in entries.size():
		var data: Dictionary = entries[i]
		var ok := int(data.have) >= int(data.need)
		var node := _plain(str(data.name), Rect2(mid - row_w / 2.0 + i * (cell + gap), cost_y, cell, 52.0))
		sheet.add_child(node)
		CookV2.box(node, "ingredient", Rect2(0, 0, cell, 52.0), 30, 0.2, "Art")
		_icon(node, data.texture as Texture2D, Vector2(cell / 2.0, 19), 28.0, "Icon")
		CookV2.box(node, "pill_ok" if ok else "pill_missing", Rect2(7, 35, cell - 14.0, 14), 34, 14.0 / 75.0, "Pill")
		var count := CookV2.at(node, "%d/%d" % [int(data.have), int(data.need)], cell / 2.0, 42.0, 12, CookV2.WHITE, "c", 12, cell - 16.0, NO_TEXT, 0, "Count")
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pair := CookV2.two_buttons(sheet, x0, x1, y1 - CookV2.Geo.BTN_H,
		{"name": "ConfirmUpgrade", "text": "Melhorar", "icon": "", "action": _upgrade},
		{"name": "ConfirmBack", "text": "Voltar", "icon": "", "action": _set_mode.bind("main")})
	for node in pair:
		node.set_meta("kind", "confirm")


func _feature_sheet(sheet: Control, x0: float, x1: float, y0: float, _y1: float) -> void:
	_sheet_title(sheet, "Escolha qual sai do varal", x0, x1, y0)
	var row := _plain("FeatureChoice", Rect2(x0, y0 + 30.0, x1 - x0, 84.0))
	sheet.add_child(row)
	var count := GameState.album.featured.size()
	var step := 92.0
	var start := (row.size.x - (count * step - 10.0)) / 2.0
	for i in count:
		var old: String = GameState.album.featured[i]
		var button := BagUi.plain_button(_swap_feature.bind(old))
		button.name = "Swap_" + old
		button.custom_minimum_size = Vector2(82, 84)
		button.position = Vector2(start + i * step, 0)
		button.size = Vector2(82, 84)
		button.focus_mode = Control.FOCUS_NONE
		var card := PhotoCard.make(old, 78.0, {"effects": false, "thumb": true})
		card.position = Vector2(2, 2)
		button.add_child(card)
		row.add_child(button)
	_txt(sheet, "Toque na foto que sai", Rect2(x0, y0 + 118.0, x1 - x0, 18), 12, SOFT, HORIZONTAL_ALIGNMENT_CENTER, 1, "SheetHint")
	CookV2.small_button(sheet, "FeatureBack", "Voltar", Rect2((x0 + x1) / 2.0 - 56.0, y0 + 142.0, 112.0, 32.0), _set_mode.bind("main"))


func _swap_feature(old: String) -> void:
	GameState.unfeature_photo(old)
	var error := GameState.feature_photo(photo_id)
	if error != "":
		Events.toast_requested.emit(error)
	_mode = "main"
	_refresh(true)


func _compare_sheet(sheet: Control, x0: float, x1: float, y0: float, _y1: float) -> void:
	var before := str(Database.photo(photo_id).get("photo", {}).get("compare", ""))
	_sheet_title(sheet, "Antes e depois", x0, x1, y0)
	var mid := (x0 + x1) / 2.0
	var old := PhotoCard.make(before, 104.0, {"effects": false})
	old.name = "BeforePhoto"
	old.position = Vector2(mid - 62.0 - 52.0, y0 + 30.0)
	sheet.add_child(old)
	CookV2.contained(sheet, "arrow", Vector2(mid, y0 + 30.0 + 52.0), 22.0, "Arrow")
	var now_card := PhotoCard.make(photo_id, 104.0, {"level": level, "effects": false})
	now_card.name = "AfterPhoto"
	now_card.position = Vector2(mid + 62.0 - 52.0, y0 + 30.0)
	sheet.add_child(now_card)
	CookV2.small_button(sheet, "CompareBack", "Voltar", Rect2(mid - 56.0, y0 + 142.0, 112.0, 32.0), _set_mode.bind("main"))
