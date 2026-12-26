class_name CookPanel
extends Control
## Cozinha nova do fogão (v2, peças `cv_*.png`, geometria em `CookV2`). O fogão usa a casca COMPACTA (`CookV2.compact_shell_geo`,
## docs/plans/cozinha/COMPACTO.md): cobre o HUD (que some enquanto ele está aberto), moldura sem placa e cabeçalho numa linha só
## (Livro de receitas, alternador Pratos | Inventar, X); depois a fila (prateleira fina, 4 espaços), bolinhas de tipo de 40 px e,
## no meio, o que muda por aba: Pratos = filtro de 3 opções + grade de 3 colunas que rola (barra própria numa faixa de 14 px);
## Inventar = `CookInvent` (panela com os espaços do tipo). A tábua de baixo é a mesma nas duas abas. A ordem dos pratos (trancados
## no fim, "Para crescer" primeiro, depois os que dá para fazer) é calculada ao abrir e ao trocar tipo/filtro e fica congelada.
## Nenhuma regra nova: fila e receitas de sempre (`GameState.cook_many`, `collect`, `content_error`...).
##
## O painel é um Control do tamanho do host (a tela do mundo), SEM escala: tudo em pixels lógicos. Toda peça `cv_*` entra por
## `CookV2.box/contained`, posta pela borda desenhada. Cada tipo de cartão (prato, espaço, bolinha, ingrediente) tem UMA função
## que o monta; escolhido × não escolhido só troca a peça do fundo. Os textos usam a fonte da madeira e encolhem para caber.
## O X (36 px) e todos os toques têm área de pelo menos 44 px (filho `Hit`, só aumenta a área, não o desenho).
##
## Aba Inventar (alternador): `CookInvent` + `CookInventPicker` (ver doc deles); `invent_mode` guarda a aba na sessão.
##
## Nós para teste: `CookPanel`, `CookToggle` (`DishesHalf`, `InventHalf`, `LockIcon` com o Inventar fechado), `CookRecipeBook`,
## `Variant` (ingrediente que diferencia pratos de mesmo nome), `Slot_<i>` (meta `state`), `CatScroll`,
## `Cat_<id>` (meta `selected`), `CatArrow`, `Filter_all|can|tiro` (meta `selected`), `DishList`, `Dish_<receita>` (meta
## `selected`), `DishScrollBar`, `DetailEmpty`, `DetailName`, `DetailTime`, `DetailGrowBadge`, `Ingredient_<item>` (meta `ok`),
## `QueueButton`, `TogetherButton` (meta `locked`), `CloseButton`.
##
## Estações de fazer coisas (bancada, liquidificador, moinho, queijaria, costura, ateliê) usam o MESMO painel (`crafting`):
## placa com o nome da estação, sem o alternador nem o livro, "Fila de produção", categorias pelo tipo do item (some com uma só),
## filtro Todos | Dá pra fazer (| Do Tiro, se algo vale para crescer), cartões sem estrelas e os botões `QueueButton` "Fazer"
## (verde, um lote) e `MakeAllButton` "Fazer ×N" (amarelo, `GameState.cook_max`). Criações (galinheiro, curral) seguem na bandeja.

const DIR := "res://assets/sprites/ui/cook_ui/"
const ART_SCALE := 1.5  # os PNGs `ck_*` (estrelas, relógio) são 1,5× o tamanho final
const INK := Palette.WOOD_INK
const ORANGE := Color8(247, 166, 32)
const RING_TRACK := Color8(224, 196, 160)
const TICK := 0.25
const MIN_TAP := 44.0
## O encaixe da aba ativa sobe (NavTab: LIFT 12 − CUSHION_TOP 3) acima do topo da arte do rodapé: o creme termina acima dele.
const TAB_LIFT := 9.0
const CARD_H := 88.0
const CARD_GAP := 6.0
const COMPACT_CARD_H := 90.0  # cartão de 3 colunas do fogão
const COMPACT_COLS := 3
const COMPACT_PAD := 4.0  # folga do nome até a borda do cartão
const CRAFT_CARD_H := 82.0  # cartão de 3 colunas das estações de fazer coisas
const LANE := 14.0

static var _current: CookPanel
## Aba escolhida no alternador (vale na sessão): false = Pratos, true = Inventar.
static var invent_mode := false

var room: RoomView
var station_id := "stove"
var crafting := false  # estação que não é o fogão: mesmo painel, sem pratos/estrelas/Cozinhar junto
var selected := ""
var filter := ""
var category := "all"
var closing := false
var geo: CookV2.Geo

var _host: Control
var _focus := ""
var _layout_key := ""
var _tick := 0.0
var _pop_slot := -1
var _blocked_main: Node
var _world_bar: CanvasItem
var _world_bar_was := false
var _catcher: Control
var _layer: Control
var _toggle: Control
var _toggle_on: Control
var _pratos: Control
var _invent: CookInvent
var _slots: Control
var _cats: CookScroll
var _arrow: Control
var _list: CookScroll
var _list_fade: TextureRect
var _filter_box: Control
var _filter_on: Control
var _detail: Control
var _bar: Control
var _thumb: Control
var _thumb_hit: Control
var _lane_x := 0.0
var _track_top := 0.0
var _track_bottom := 0.0
var _grid_top := 0.0
var _grid_bottom := 0.0
var _card_w := 0.0
var _gap := CARD_GAP  # espaço entre cartões (as estações de fazer coisas têm mais respiro)
var _dish_nodes: Dictionary = {}
var _cat_nodes: Dictionary = {}
var _filter_nodes: Dictionary = {}
var _list_key := ""
var _slot_key := ""
var _detail_key := ""
var _tabs_step := 0.0
var _thumb_drag := false
var _category_defs: Array[Dictionary] = []
var _card_h := CARD_H
var _cols := 2
var _stage: StageScene
var _stage_key := ""
var _guided := ""  # a frase da lição, dita por quem recebe na bancada enquanto nada foi escolhido
var _stage_hold := ""
var _stage_hold_until := 0
var _hud_held := false
var _order: Array[String] = []  # ordem congelada dos pratos do tipo/filtro atual (guarda também os que saíram da vista)
var _order_key := ""
var _variants: Dictionary = {}  # id do prato -> item que o diferencia de outro de mesmo nome
var _invent_locked := false


# --- Abrir / fechar ---------------------------------------------------------------------

## Abre a cozinha do fogão (troca o que estiver aberto). `focus` = receita pedida pelo "Ir" (já escolhida).
static func open(for_room: RoomView, id: String = "stove", focus: String = "") -> CookPanel:
	if is_instance_valid(_current):
		_current.close(true)
	NotebookScreen.close_current(true)
	FramePanel.close_current(true)
	# O fogão é a cozinha em tela cheia; as outras estações de fazer coisas são a oficina.
	var panel: CookPanel = load("res://scripts/ui/%s_panel.gd" % ("kitchen" if id == "stove" else "workshop")).new()
	panel.name = "CookPanel"
	panel.room = for_room
	panel.station_id = id
	panel.crafting = id != "stove"
	_current = panel
	panel._build(focus)
	return panel


static func current() -> CookPanel:
	return _current if is_instance_valid(_current) and not _current.closing else null


static func is_open_for(for_room: RoomView) -> bool:
	var panel := current()
	return panel != null and panel.room == for_room


static func close_current(immediate: bool = false) -> void:
	var panel := current()
	if panel != null:
		panel.close(immediate)


func close(immediate: bool = false) -> void:
	if closing:
		return
	closing = true
	if _current == self:
		_current = null
	if Events.state_changed.is_connected(_on_state_changed):
		Events.state_changed.disconnect(_on_state_changed)
	if Events.sheet_requested.is_connected(_on_sheet):
		Events.sheet_requested.disconnect(_on_sheet)
	if is_instance_valid(_host) and _host.resized.is_connected(_apply_layout):
		_host.resized.disconnect(_apply_layout)
	if is_instance_valid(_blocked_main):
		_blocked_main.call("set_row2_blocker", "cook_panel", false)
	_hold_hud(false)
	if is_instance_valid(_world_bar) and _world_bar_was:
		_world_bar.visible = true  # a pílula do mundo e os rostos voltam
	_world_bar = null
	if is_instance_valid(_catcher):
		_catcher.queue_free()
	if immediate or Motion.reduced or not is_inside_tree():
		queue_free()
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "modulate:a", 0.0, Motion.POP_OUT)
	tween.chain().tween_callback(queue_free)


func _exit_tree() -> void:
	_hold_hud(false)
	if _current == self:
		_current = null
	if is_instance_valid(_catcher):
		_catcher.queue_free()


func _on_sheet(_title: String, _content: Control) -> void:
	close(true)


# --- Montagem ---------------------------------------------------------------------------

func _build(focus: String) -> void:
	_host = room.get_tree().root.find_child("WorldsScreen", true, false) as Control
	if _host == null:
		_host = room.get_parent() as Control
	_focus = focus
	if focus != "" and Database.recipes.has(focus) and str(Database.recipes[focus].get("station", "")) == station_id:
		selected = focus
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 4
	z_as_relative = false
	# Toque fora do painel só o fecha (o toque é engolido: o mapa não reage).
	_catcher = CookV2.make_catcher(_host, "CookCatcher", func() -> void: close())
	_host.add_child(self)
	_apply_layout()
	var book_focus := focus.trim_prefix("together:")
	if book_focus.begins_with("recipe:"):
		selected = book_focus.trim_prefix("recipe:")
	elif book_focus.begins_with("dish:"):
		selected = "k_%s_%s" % [book_focus.get_slice(":", 1), book_focus.get_slice(":", 2)]
	if not crafting:
		var picks_dish := book_focus.begins_with("recipe:") or book_focus.begins_with("dish:")  # pedir um prato volta à aba Pratos
		_set_mode((focus == "invent" or focus.begins_with("invent:") or (invent_mode and not picks_dish)) and GameState.invent_open())
		if focus.begins_with("invent:") and GameState.invent_open():
			_prefill_invent(focus.trim_prefix("invent:"))
	if not crafting and focus.begins_with("together:") and selected != "":
		_set_mode(false)
		_together_selected.call_deferred()
	_host.resized.connect(_apply_layout)
	Events.state_changed.connect(_on_state_changed)
	Events.sheet_requested.connect(_on_sheet)
	_refresh_all()
	_blocked_main = _find_main()
	if _blocked_main != null:
		_blocked_main.call("set_row2_blocker", "cook_panel", true)  # a linha 2 do HUD dá lugar ao painel
	_sync_hud()
	_world_bar = _host.find_child("WorldBar", true, false) as CanvasItem
	if _world_bar != null:
		_world_bar_was = _world_bar.visible
		_world_bar.visible = false  # pílula do mundo e rostos somem enquanto a cozinha está aberta (como a barra da horta)
	if selected != "":
		_scroll_to_selected.call_deferred()
	if not Motion.reduced:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.14)


## "Cozinhar" de um amigo: abre o Inventar no tipo do prato com os ingredientes que você já tem nos espaços;
## os que faltam ficam vazios e um aviso diz quais.
func _prefill_invent(key: String) -> void:
	var info := DishRules.parse_key(key)
	if info.is_empty():
		return
	var type_id := str(info.type)
	CookInvent.type_id = type_id
	var used: Dictionary = {}
	var picks: Array = []
	var missing: PackedStringArray = []
	for ingredient: String in info.ingredients:
		var chosen_item := ""
		for item: String in DishRules.ingredient(ingredient).get("items", []):
			if GameState.inventory.count(item) > int(used.get(item, 0)):
				chosen_item = item
				break
		if chosen_item == "":
			missing.append(Database.item_name(DishRules.main_item(ingredient)))
		else:
			used[chosen_item] = int(used.get(chosen_item, 0)) + 1
		picks.append(chosen_item)
	CookInvent.picked = ""
	CookInvent.chosen[type_id] = picks
	CookInvent.friend_missing = {}
	for i in picks.size():
		if str(picks[i]) == "":
			CookInvent.friend_missing[i] = str(info.ingredients[i])
	if _invent != null:
		_invent.refresh()
	if not missing.is_empty():
		Events.toast_requested.emit("Falta: " + ", ".join(missing))


## O fogão compacto cobre o HUD; com o Cozinhar junto por cima o HUD volta (o layout do minigame conta com ele).
func _sync_hud() -> void:
	_hold_hud(not crafting and not closing and CookTogether.current() == null)


func _hold_hud(on: bool) -> void:
	if on == _hud_held or not is_instance_valid(_blocked_main) or not _blocked_main.has_method("set_hud_hidden"):
		return
	_hud_held = on
	_blocked_main.call("set_hud_hidden", "cook_panel", on)


func _find_main() -> Node:
	var node: Node = room
	while node:
		if node.has_method("set_row2_blocker"):
			return node
		node = node.get_parent()
	return null


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE:
		if _invent != null and _invent.picker_open():
			_invent.close_picker()
			get_viewport().set_input_as_handled()
			return
		close()
		get_viewport().set_input_as_handled()


func _plain(node_name: String, pos: Vector2, new_size: Vector2) -> Control:
	var node := Control.new()
	node.name = node_name
	node.position = pos
	node.size = new_size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func tex(file: String) -> Texture2D:
	return load(DIR + "ck_" + file + ".png") as Texture2D


## Imagem no retângulo do Figma (suave, sem pegar o toque). `size` vazio = tamanho do PNG ÷ 1,5.
static func pic(file: String, pos: Vector2, node_name: String = "", new_size: Vector2 = Vector2.ZERO) -> TextureRect:
	var result := TextureRect.new()
	result.texture = tex(file)
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_SCALE
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.position = pos
	result.size = new_size if new_size != Vector2.ZERO else result.texture.get_size() / ART_SCALE
	if node_name != "":
		result.name = node_name
	return result


## Arte das estrelas do prato (0 = nunca feito; 1 a 3 = melhores estrelas). O detalhe usa as mesmas, no tamanho dele.
static func stars_texture(count: int, detail: bool) -> Texture2D:
	if count <= 0:
		return tex("stars_0_detail" if detail else "stars_0")
	return tex("stars_%d" % clampi(count, 1, 3))

## Estrelas do prato centradas em `center` (unidades do Figma), na razão da própria arte (0 = nunca feito; as de 1 a 3 têm
## margens diferentes das vazias, por isso o tamanho vem da textura e não de uma caixa fixa).
static func stars_pic(count: int, center: Vector2, detail: bool, node_name: String) -> TextureRect:
	var texture := stars_texture(count, detail)
	var factor := 1.0 if detail and count > 0 else 1.0 / ART_SCALE
	var size := texture.get_size() * factor
	var result := pic("stars_0", center - size / 2.0, node_name, size)
	result.texture = texture
	result.set_meta("count", count)
	return result


## Torna um Control tocável (toque curto, solto dentro dele).
static func tappable(control: Control, action: Callable) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.on_tap(control, action)


## Aumenta só a área de toque de um Control (sem mudar o desenho): um filho invisível `Hit` que sai `grow` (esq, cima, dir,
## baixo, em unidades) da caixa dele e leva o toque curto (`action`) ou o gesto bruto (`on_input`). O próprio Control deixa
## de pegar o toque.
static func widen(control: Control, grow: Vector4, action: Callable = Callable(), on_input: Callable = Callable()) -> Control:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hit := Control.new()
	hit.name = "Hit"
	hit.mouse_filter = Control.MOUSE_FILTER_STOP
	var fit := func() -> void:
		hit.position = Vector2(-grow.x, -grow.y)
		hit.size = control.size + Vector2(grow.x + grow.z, grow.y + grow.w)
	fit.call()
	control.resized.connect(fit)
	control.add_child(hit)
	if action.is_valid():
		UiKit.on_tap(hit, action)
	if on_input.is_valid():
		hit.gui_input.connect(on_input)
	return hit


## Rótulo da fonte da madeira no retângulo `box`: a maior fonte (entre `min_px` e `base_px`) em que o texto cabe em
## `max_lines` linhas dentro da caixa; cortado com reticências se ainda assim não couber.
static func label(value: String, box: Rect2, base_px: int, min_px: int = 12, max_lines: int = 1, color: Color = INK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, fixed_px: int = 0, outline: int = 0) -> Label:
	var result := Label.new()
	result.text = value
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.horizontal_alignment = align
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result.position = box.position
	result.size = box.size
	result.clip_text = true
	result.add_theme_constant_override("line_spacing", 0)  # a medida do texto não conta o espaço extra entre linhas
	result.theme = HomeUi.theme(base_px, color)
	var font := result.get_theme_font("font")
	var chosen := min_px
	if fixed_px > 0:
		base_px = fixed_px
		min_px = fixed_px
		chosen = fixed_px
	for px in range(base_px, min_px - 1, -1):
		var measured := font.get_multiline_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, box.size.x, px)
		var lines := int(round(measured.y / maxf(1.0, font.get_height(px))))
		if measured.y <= box.size.y + 0.5 and lines <= max_lines and measured.x <= box.size.x + 0.5:
			chosen = px
			break
	result.theme = HomeUi.theme(chosen, color, INK, outline) if outline > 0 else HomeUi.theme(chosen, color)
	if max_lines > 1:
		result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		result.max_lines_visible = max_lines
	result.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return result


## Maior fonte (até `base_px`) em que TODOS os textos cabem na caixa em `max_lines` linhas: o mesmo tamanho para todos
## os cartões iguais. Calculado uma vez por caixa e guardado.
static var _fixed: Dictionary = {}


static func fixed_size(key: String, texts: Array, box: Vector2, base_px: int, max_lines: int) -> int:
	if _fixed.has(key):
		return int(_fixed[key])
	var font := HomeUi.theme(base_px, INK).default_font
	var chosen := 8
	for px in range(base_px, 7, -1):
		var fits := true
		for text: String in texts:
			var measured := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, box.x, px)
			var lines := int(round(measured.y / maxf(1.0, font.get_height(px))))
			if measured.y > box.y + 0.5 or lines > max_lines or measured.x > box.x + 0.5:
				fits = false
				break
		if fits:
			chosen = px
			break
	_fixed[key] = chosen
	return chosen


## Nomes de todos os pratos / ingredientes do fogão (para medir o pior caso).
static func stove_output_names() -> Array:
	var result: Array = []
	for id in Database.recipes_for("stove"):
		result.append(Database.item_name(Database.recipe_output(Database.recipes[id])))
	return result


static func stove_input_names() -> Array:
	var result: Array = []
	for id in Database.recipes_for("stove"):
		for item_id: String in GameState.recipe_inputs(id):
			var text := Database.item_name(item_id)
			if not text in result:
				result.append(text)
	return result


## Largura do texto na fonte da madeira.
static func text_width(value: String, px: int) -> float:
	var font := HomeUi.theme(px, INK).default_font
	return font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## Comida ilustrada do item; sem ela, o ícone pixel (nítido) centrado na caixa.
static func dish_pic(item: String, box: Rect2, node_name: String = "") -> TextureRect:
	var food := StationWood.food_texture(item)
	var result := TextureRect.new()
	result.texture = food if food != null else Database.item_icon(item)
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if food != null else CanvasItem.TEXTURE_FILTER_NEAREST
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.position = box.position
	result.size = box.size
	if node_name != "":
		result.name = node_name
	return result


## NinePatch no sistema de unidades do Figma: a textura vale 1,5× o tamanho final, então o desenho é reduzido por 1/1,5
## dentro de um Control comum (só a região lisa do meio estica; as pontas e as setinhas ficam intactas).
class Nine extends Control:
	var inner := NinePatchRect.new()

	func _init(texture: Texture2D, margins: Vector4i) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.texture = texture
		inner.patch_margin_left = margins.x
		inner.patch_margin_top = margins.y
		inner.patch_margin_right = margins.z
		inner.patch_margin_bottom = margins.w
		inner.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
		inner.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
		inner.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.scale = Vector2.ONE / CookPanel.ART_SCALE
		add_child(inner)
		resized.connect(_fit)

	func _fit() -> void:
		inner.size = size * CookPanel.ART_SCALE



# --- Quadro -----------------------------------------------------------------------------

## Topo = placa logo abaixo da linha 1 do HUD; fundo = miolo creme 3 px acima do encaixe da aba ativa. Refaz a tela só quando
## a geometria muda (tamanho da tela ou posição do rodapé); escolha, filtro, categoria e rolagem de lista ficam nas variáveis.
func _apply_layout() -> void:
	if closing or not is_instance_valid(_host):
		return
	var g := CookV2.shell_geo(_host, _has_banner()) if crafting else CookV2.compact_shell_geo(_host)
	if g.key == _layout_key:
		return
	_layout_key = g.key
	_rebuild(g)


func _rebuild(g: CookV2.Geo) -> void:
	if crafting:
		_shift_geo(g)
	geo = g
	position = Vector2.ZERO
	size = _host.size
	if is_instance_valid(_layer):
		remove_child(_layer)
		_layer.queue_free()
	if is_instance_valid(_stage):
		remove_child(_stage)
		_stage.queue_free()
		_stage = null
	_dish_nodes.clear()
	_cat_nodes.clear()
	_filter_nodes.clear()
	_list_key = ""
	_slot_key = ""
	_detail_key = ""
	_layer = _plain("Layer", Vector2.ZERO, size)
	add_child(_layer)
	_build_frame()
	_build_header()
	_build_queue()
	CookV2.box(_layer, "plank", g.plank, 48, CookV2.Geo.PLANK_K, "Plank")
	_pratos = _plain("PratosView", Vector2.ZERO, size)
	_layer.add_child(_pratos)
	_build_cats()
	_build_filters()
	_build_list()
	_build_bar()
	_detail = _plain("Detail", Vector2.ZERO, size)
	_pratos.add_child(_detail)
	if not crafting:
		_invent = CookInvent.new()
		_layer.add_child(_invent)
		_invent.layout(g)
	_build_close()
	_apply_mode()
	_refresh_all()


func _build_frame() -> void:
	if geo.compact:
		CookV2.build_compact_frame(_layer, geo)
		return
	CookV2.build_frame(_layer, geo, str(Database.stations.get(station_id, {}).get("name", "Fogão")))
	_build_stage()


## Estação com cena: o personagem fica num banner fora da moldura (de y = 0 até a junção), então o miolo creme é todo da fila,
## da lista e da tábua.
func _has_banner() -> bool:
	return crafting and StageScene.scene_for_station(station_id) != ""


## Estação de fazer coisas: a fila vem logo no topo, sem a linha de filtros, a lista usa mais colunas e a tábua de baixo vira
## uma linha só (ingredientes + Fazer + Fazer ×N).
func _shift_geo(g: CookV2.Geo) -> void:
	var y := g.cream_top + 6.0
	g.label_y = y + 6.0
	y += 13.0
	# Fila: espaços de 54 px (a prateleira acompanha).
	g.slot = 52.0
	var tray_top := CookV2.SHELF_TRAY_TOP * CookV2.SHELF_K
	var lip := (CookV2.SHELF_LIP_BOT - CookV2.SHELF_TRAY_BOT) * CookV2.SHELF_K
	var shelf_w := g.iw + 6.0 - 2.0 * CRAFT_IN
	var shelf_h := roundf(tray_top + 4.0 + g.slot - 3.0 + lip)
	g.shelf = Rect2(g.ix0 - 3.0 + CRAFT_IN, y, shelf_w, shelf_h)
	var inner_l := g.shelf.position.x + 26.0 * CookV2.SHELF_K + 6.0
	var inner_r := g.shelf.position.x + shelf_w - 26.0 * CookV2.SHELF_K - 6.0
	var gap := (inner_r - inner_l - 4.0 * g.slot) / 3.0
	g.slot_y = y + tray_top + 4.0
	g.slot_xs.clear()
	for i in 4:
		g.slot_xs.append(inner_l + i * (g.slot + gap))
	y += shelf_h + 3.0
	g.tabs_y = y
	if _categories().size() > 2:
		y += CookV2.Geo.DISC + 20.0 + _tabs_tall(g)
	g.mid_top = y
	g.types_bot = y - 4.0
	# Tábua de uma linha só.
	var plank_h := CRAFT_PLANK_H
	g.plank = Rect2(g.ix0 + 11.0, g.cream_bot - 14.0 - plank_h, g.iw - 22.0, plank_h)
	g.px0 = g.plank.position.x + CRAFT_IN
	g.px1 = g.plank.position.x + g.plank.size.x - CRAFT_IN
	g.py = g.plank.position.y + (plank_h - 50.0) / 2.0
	g.btn_y = g.plank.position.y + (plank_h - CookV2.Geo.BTN_H) / 2.0


## Cena do personagem no topo do painel de estação (nada se a estação não tem cena).
func _build_stage() -> void:
	_stage = null
	_stage_key = ""
	if not _has_banner():
		return
	_stage = StageScene.make(StageScene.scene_for_station(station_id), Vector2(size.x, CookV2.banner_height(size.y)), true, true)
	add_child(_stage)
	move_child(_stage, 0)  # abaixo da moldura (que leva a placa de título sobre a junção)


## Fala e destaque da cena conforme a escolha: nada → "idle"; dá → "ready"; falta ingrediente → "missing"; fila cheia → "full".
func _update_stage() -> void:
	if _stage == null or not is_instance_valid(_stage):
		return
	var entry := _entry(selected) if selected != "" else {}
	var scene := _stage.scene_id
	if entry.is_empty():
		_stage.set_showcase("", "", "")
		_say_once("idle|" + _guided, _guided if _guided != "" else StageScene.fala(scene, "idle"))
		return
	var effect := str(entry.get("effect", ""))
	if effect != "":
		_stage.set_showcase(str(entry.output), str(entry.name), effect, "")  # a vara diz o que pega (a frase do efeito)
	else:
		_stage.set_showcase(str(entry.output), str(entry.name), TimeText.short(int(entry.seconds)), "clock")
	var name_text := Database.item_name(str(entry.output))
	var error := str(entry.error)
	if error == "":
		_say_once("ready|" + selected, StageScene.fala(scene, "ready", {"item": name_text}))
		return
	var missing := _first_missing(entry)
	if missing != "":
		_say_once("missing|%s|%s" % [selected, missing], StageScene.fala(scene, "missing", {"missing": missing}))
	elif error.to_lower().contains("fila"):
		_say_once("full|" + selected, StageScene.fala(scene, "full"))
	else:
		_say_once("error|%s|%s" % [selected, error], error)


## A lição fala pela boca de quem está na cena (o mesmo contrato da `MarketStall`).
func can_guide() -> bool:
	return is_instance_valid(_stage)


func guide_say(text: String) -> void:
	if text != _guided:
		_guided = text
		_update_stage()


func guide_hush() -> void:
	guide_say("")


## Só troca a fala quando a situação mudou (e não por cima da fala de "feito" logo depois de agir).
func _say_once(key: String, text: String) -> void:
	if key == _stage_key:
		return
	if _stage_hold != "" and key.get_slice("|", 1) == _stage_hold and Time.get_ticks_msec() < _stage_hold_until:
		return
	_stage_key = key
	_stage.say(text)


## Nome do primeiro ingrediente que falta na mochila ("" se nada falta).
func _first_missing(entry: Dictionary) -> String:
	var inputs: Dictionary = entry.inputs
	for item_id: String in inputs:
		if GameState.inventory.count(item_id) < int(inputs[item_id]):
			return Database.item_name(item_id)
	return ""


## Depois de mandar fazer: fala "feito", animação própria e o ícone voando até o espaço da fila.
func _stage_done(slot_index: int, output: String) -> void:
	if _stage == null or not is_instance_valid(_stage):
		return
	_stage_hold = selected
	_stage_hold_until = Time.get_ticks_msec() + 2500
	_stage_key = "done|" + selected
	_stage.say(StageScene.fala(_stage.scene_id, "done"))
	_stage.celebrate("make")
	if slot_index >= 0 and slot_index < geo.slot_xs.size() and not Motion.reduced:
		var from := _stage.item_point()
		var to := Vector2(geo.slot_xs[slot_index] + geo.slot / 2.0, geo.slot_y + 21.0)
		var icon := CookV2.item(_layer, output, from, 34.0, "FlyIcon")
		var flight := Motion.fly_arc(icon, icon.position, to - icon.size / 2.0, 0.45)
		flight.tween_callback(icon.queue_free)


const CRAFT_PLANK_H := 72.0
const CRAFT_GAP := 8.0
const CRAFT_IN := 12.0   # folga extra do lado esquerdo da lista (e da tábua) até a curva do miolo creme
const CRAFT_BTN_W := 70.0
const CRAFT_BTN_W_COMPACT := 56.0  # com três ingredientes (vara de molinete)
const IMG_CENTER_X := 510.0

func _build_header() -> void:
	var g := geo
	if crafting:
		CookV2.at(_layer, "Fila de produção", g.ix0 + 2.0 + CRAFT_IN, g.label_y, 12, CookV2.INK, "l", 9, 0.0, Color(0, 0, 0, 0), 0, "QueueLabel")
		return
	# Cabeçalho numa linha só sobre a viga: Livro de receitas, alternador Pratos | Inventar e (depois) o X.
	var book := CookV2.header_button(_layer, "CookRecipeBook", "book", Vector2(36.0, g.header_y), _open_recipe_book)
	book.modulate = Color.WHITE if GameState.recipe_book_open() else Color(1, 1, 1, 0.55)
	var tg := g.toggle
	_toggle = _plain("CookToggle", tg.position, tg.size)
	_layer.add_child(_toggle)
	CookV2.box(_toggle, "filter", Rect2(Vector2.ZERO, tg.size), 50, tg.size.y / 96.0, "Track")
	CookV2.button(_toggle, "DishesHalf", Rect2(0, 0, tg.size.x / 2.0, tg.size.y), _set_mode.bind(false))
	CookV2.button(_toggle, "InventHalf", Rect2(tg.size.x / 2.0, 0, tg.size.x / 2.0, tg.size.y), _open_invent)
	_toggle_on = null
	_style_toggle()


func _style_toggle() -> void:
	if _toggle == null:
		return
	if is_instance_valid(_toggle_on):
		_toggle.remove_child(_toggle_on)
		_toggle_on.queue_free()
	for old in ["TextDishes", "TextInvent", "LockIcon"]:
		var node := _toggle.get_node_or_null(old)
		if node != null:
			_toggle.remove_child(node)
			node.queue_free()
	var half := geo.toggle.size.x / 2.0
	var height := geo.toggle.size.y
	_toggle_on = CookV2.box(_toggle, "filter_on", Rect2(half if invent_mode else 0.0, 0, half, height), 50, height / 96.0, "On")
	_toggle.move_child(_toggle_on, 1)
	CookV2.txt(_toggle, "Pratos", Rect2(0, 0, half, height), 15, CookV2.INK_SOFT if invent_mode else CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, Color(0, 0, 0, 0), 0, "TextDishes")
	_invent_locked = not GameState.invent_open()
	var shift := 14.0 if _invent_locked else 0.0  # o cadeado fica ao lado do texto apagado
	var text := CookV2.txt(_toggle, "Inventar", Rect2(half + shift, 0, half - shift, height), 15, CookV2.INK if invent_mode else CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, Color(0, 0, 0, 0), 0, "TextInvent")
	if _invent_locked:
		text.modulate.a = 0.6
		var lock := CookV2.file_texture(HomeUi.DIR + "farm_lock.png")
		var text_w := CookPanel.text_width("Inventar", 15)
		var left := half + shift + (half - shift - text_w) / 2.0
		CookV2.picture(_toggle, lock, Vector2(left - 9.0, height / 2.0 - 1.0), Vector2(12, 12.0 * lock.get_height() / lock.get_width()), "LockIcon")


## X de madeira no canto de cima à direita (peça comum do `CookV2`).
func _build_close() -> void:
	if geo.compact:
		CookV2.build_compact_close(_layer, geo, func() -> void: close())
		return
	CookV2.build_close(_layer, geo, func() -> void: close())


## A aba Inventar e o Livro de receitas só abrem no capítulo em que a história os apresenta.
func _open_invent() -> void:
	if GameState.invent_open():
		_set_mode(true)
	else:
		Events.toast_requested.emit("Continue a História")


func _open_recipe_book() -> void:
	if GameState.recipe_book_open():
		PetNotebook.open("recipes")
	else:
		Events.toast_requested.emit("Continue a História")


## Troca de aba: Pratos (bolinhas, filtro, grade, tábua do prato) × Inventar (`CookInvent`). A fila e a moldura são as mesmas.
func _set_mode(on: bool) -> void:
	invent_mode = on
	_apply_mode()


func _apply_mode() -> void:
	if _pratos == null or _invent == null:
		return
	_pratos.visible = not invent_mode
	_invent.visible = invent_mode
	_style_toggle()
	if not invent_mode:
		_invent.close_picker()
	else:
		_invent.refresh()


# --- Bolinhas de tipo (categorias) ------------------------------------------------------------

## Categorias reais: Todos, um por tipo de prato já aberto no dia (`invent.json → dish_types`) e Outros (receitas sem tipo).
func _categories() -> Array[Dictionary]:
	if crafting:
		return _craft_categories()
	var result: Array[Dictionary] = [{"id": "all", "name": "Todos", "item": "", "bowl": "papinha"}]
	for def: Dictionary in CookInvent.dish_types():
		if GameState.dish_type_open(str(def.id)):
			result.append({"id": str(def.id), "name": str(def.get("plural", def.name)), "item": str(def.dish), "bowl": str(def.id)})
	result.append({"id": "other", "name": "Outros", "item": "treat_box", "bowl": ""})
	return result


## Estação de fazer coisas: Todos + um grupo por tipo do item que sai (Materiais, Produtos, Para o Tiro...; sem tipo = Outros).
func _craft_categories() -> Array[Dictionary]:
	var result: Array[Dictionary] = [{"id": "all", "name": "Todos", "item": "", "bowl": ""}]
	var seen := {}
	for id in StationTray.recipe_ids(station_id):
		var output := Database.recipe_output(Database.recipes[id])
		var kind := _craft_kind(output)
		if str(result[0].item) == "":
			result[0].item = output
		if seen.has(kind):
			continue
		seen[kind] = true
		result.append({"id": kind, "name": _craft_name(kind), "item": output, "bowl": ""})
	return result


## Grupos da bancada (A9): o que sai de lá, em quatro bolinhas fáceis de entender.
const WORKBENCH_GROUPS := {"material": "Materiais", "sell": "Para vender", "tiro": "Para o Tiro", "tool": "Ferramentas"}


func _craft_name(kind: String) -> String:
	if station_id == "workbench" and WORKBENCH_GROUPS.has(kind):
		return str(WORKBENCH_GROUPS[kind])
	return str(SheetBuilder.CATEGORIES.get(kind, "Outros"))


func _craft_kind(output: String) -> String:
	if station_id == "workbench":
		if Database.fishing.get("rods", {}).has(output) or output == "lantern":
			return "tool"  # vara de pesca e lanterna: ferramentas
		match str(Database.items.get(output, {}).get("category", "")):
			"material", "trail": return "material"
			"product": return "sell"
			"keepsake": return "tiro"
		return "other"
	var kind := str(Database.items.get(output, {}).get("category", ""))
	return kind if SheetBuilder.CATEGORIES.has(kind) else "other"


## Altura extra da fileira de bolinhas quando algum nome ("Para vender") vai para duas linhas.
func _tabs_tall(g: CookV2.Geo) -> float:
	var defs := _categories()
	var lay := CookV2.tab_layout(g, defs.size(), CRAFT_IN if crafting else 0.0)
	var label_width := float(lay.label)
	for def: Dictionary in defs:
		if CookV2.tab_label_wraps(str(def.name), label_width, g.name_min):
			return 10.0
	return 0.0


func _build_cats() -> void:
	var g := geo
	_category_defs = _categories()
	if crafting and _category_defs.size() <= 2:
		return  # um tipo só: a fileira de bolinhas não ajuda
	var side := CRAFT_IN if crafting else 0.0
	var lay := CookV2.tab_layout(g, _category_defs.size(), side)
	_tabs_step = float(lay.step)
	_cats = CookScroll.new()
	_cats.name = "CatScroll"
	_cats.vertical = false
	_cats.position = Vector2(float(lay.x), g.tabs_y)
	var label_width := float(lay.label)
	var pad := float(lay.pad)
	var tall := _tabs_tall(g)
	_cats.size = Vector2(float(lay.avail) + pad * 2.0, g.disc + 20.0 + tall)
	_cats.content.size = Vector2(pad * 2.0 + g.disc + float(_category_defs.size() - 1) * _tabs_step, g.disc + 20.0 + tall)
	_pratos.add_child(_cats)
	for i in _category_defs.size():
		var def := _category_defs[i]
		var bowl := CookV2.bowl_texture(str(def.bowl)) if str(def.bowl) != "" else null
		var card := CookV2.tab_card("Cat_" + str(def.id), str(def.name), bowl, str(def.item) if bowl == null else "", false, str(def.id) == category, label_width, g.name_px, g.disc, g.name_min)
		card.position = Vector2(pad + i * _tabs_step, 0)
		card.set_meta("on_tap", _select_category.bind(str(def.id)))
		_cats.content.add_child(card)
		_cat_nodes[str(def.id)] = card
	_arrow = CookV2.button(_pratos, "CatArrow", Rect2(float(lay.arrow_x), g.tabs_y + g.disc / 2.0 - g.arrow / 2.0, g.arrow, g.arrow), _scroll_categories)
	CookV2.contained(_arrow, "arrow", Vector2(g.arrow, g.arrow) / 2.0, g.arrow, "Art")
	_arrow.visible = _cats.content.size.x > _cats.size.x + 1.0  # todas cabem: a seta não tem para onde levar


func _select_category(id: String) -> void:
	category = id
	_update_categories()
	_refresh_list()


func _update_categories() -> void:
	for id: String in _cat_nodes:
		var card: Control = _cat_nodes[id]
		var on := id == category
		if bool(card.get_meta("selected", false)) != on:
			CookV2.set_tab_art(card, on)


## A seta ">" rola uma bolinha; no fim, volta ao começo.
func _scroll_categories() -> void:
	if _cats.offset >= _cats.max_offset() - 1.0:
		_cats.scroll_to(0.0)
	else:
		_cats.scroll_to(minf(_cats.offset + _tabs_step, _cats.max_offset()))


# --- Filtros ----------------------------------------------------------------------------

const FILTER_H := 28.0
const FILTERS := [["all", "Todos"], ["can", "Dá pra fazer"], ["tiro", "Do Tiro"]]
var _filters: Array = FILTERS


## Fogão: os três filtros. Estações de fazer coisas: "Do Tiro" só se algo dali vale para o crescimento.
func _filter_defs() -> Array:
	if not crafting:
		return FILTERS
	var foods := StationTray.growth_foods()
	for id in StationTray.recipe_ids(station_id):
		if Database.recipe_output(Database.recipes[id]) in foods:
			return FILTERS
	return FILTERS.slice(0, 2)


func _build_filters() -> void:
	var g := geo
	if crafting:
		_filter_box = null  # a fila e a cena já ocupam o alto; a lista de uma estação é curta
		_filters = FILTERS.slice(0, 2)
		return
	_filters = _filter_defs()
	var height := FILTER_H
	_filter_box = _plain("Filters", Vector2(g.ix0, g.mid_top), Vector2(g.iw, height))
	_pratos.add_child(_filter_box)
	CookV2.box(_filter_box, "filter", Rect2(0, 0, g.iw, height), 50, height / 96.0, "Track")
	var seg := g.iw / float(_filters.size())
	for j in _filters.size():
		var id: String = _filters[j][0]
		var node := CookV2.button(_filter_box, "Filter_" + id, Rect2(j * seg, 0, seg, height), _toggle_filter.bind(id))
		node.set_meta("selected", false)
		_filter_nodes[id] = node
	_filter_on = null


## Um filtro por vez; "Todos" não filtra e tocar de novo no escolhido volta a Todos.
func _toggle_filter(id: String) -> void:
	filter = "" if (id == "all" or filter == id) else id
	_update_filters()
	_refresh_list()


func _update_filters() -> void:
	if _filter_box == null:
		return
	if is_instance_valid(_filter_on):
		_filter_box.remove_child(_filter_on)
		_filter_on.queue_free()
	for old in _filter_box.get_children():
		if str(old.name).begins_with("Decor"):
			_filter_box.remove_child(old)
			old.queue_free()
	var height := FILTER_H
	var seg := geo.iw / float(_filters.size())
	var current := filter if filter != "" else "all"
	for j in _filters.size():
		var id: String = _filters[j][0]
		var on := id == current
		(_filter_nodes[id] as Control).set_meta("selected", on)
		if on:
			_filter_on = CookV2.box(_filter_box, "filter_on", Rect2(j * seg, 0, seg, height), 50, height / 96.0, "On")
			_filter_box.move_child(_filter_on, 1)
	for j in _filters.size():
		var on_here: bool = _filters[j][0] == current
		var text_rect := Rect2(j * seg + 3.0, 0, seg - 6.0, height)
		if _filters[j][0] == "tiro":
			# A patinha ao lado de "Do Tiro" é a legenda do selo dos cartões.
			var left := j * seg + (seg - CookPanel.text_width("Do Tiro", 13) - 18.0) / 2.0
			CookV2.paw_badge(_filter_box, Vector2(left + 7.0, height / 2.0), 14.0, "DecorPaw")
			text_rect = Rect2(left + 16.0, 0, CookPanel.text_width("Do Tiro", 13) + 4.0, height)
		CookV2.txt(_filter_box, str(_filters[j][1]), text_rect, 13, CookV2.INK if on_here else CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, Color(0, 0, 0, 0), 0, "DecorText%d" % j)
	# Divisórias entre os trechos que não encostam no escolhido.
	for boundary in range(1, _filters.size()):
		var left_on: bool = _filters[boundary - 1][0] == current
		var right_on: bool = _filters[boundary][0] == current
		if left_on or right_on:
			continue
		var line := ColorRect.new()
		line.name = "DecorLine%d" % boundary
		line.color = CookV2.LINE
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.position = Vector2(boundary * seg - 0.5, height / 2.0 - 7.0)
		line.size = Vector2(1, 14)
		_filter_box.add_child(line)


# --- Lista de pratos --------------------------------------------------------------------

func _build_list() -> void:
	var g := geo
	_grid_top = g.mid_top + 4.0 if crafting else g.list_top
	_grid_bottom = g.plank.position.y - (7.0 if crafting else 5.0)
	var inset := CRAFT_IN if crafting else 0.0
	_gap = CRAFT_GAP if crafting else CARD_GAP
	var grid_w := g.iw - LANE - 5.0 - inset
	_cols = _craft_columns(grid_w) if crafting else COMPACT_COLS
	_card_h = (CRAFT_CARD_H if _cols == 3 else CARD_H) if crafting else COMPACT_CARD_H
	_card_w = (grid_w - _gap * (_cols - 1)) / float(_cols)
	_card_w = floorf(_card_w)  # inteiro: todos os cartões do mesmo tamanho
	_list = CookScroll.new()
	_list.name = "DishList"
	_list.position = Vector2(g.ix0 - 4.0 + inset, _grid_top - 4.0)
	_list.size = Vector2(grid_w + 8.0, _grid_bottom - _grid_top + 4.0)
	_list.scrolled.connect(_sync_bar)
	_pratos.add_child(_list)
	# Esmaece a beirada de baixo (12 px) quando ainda há lista para ver.
	var gradient := Gradient.new()
	gradient.set_color(0, Color(CookV2.CREAM_BG, 0.0))
	gradient.set_color(1, CookV2.CREAM_BG)
	var fade := GradientTexture2D.new()
	fade.gradient = gradient
	fade.fill_from = Vector2(0, 0)
	fade.fill_to = Vector2(0, 1)
	fade.width = 8
	fade.height = 12
	_list_fade = TextureRect.new()
	_list_fade.name = "ListFade"
	_list_fade.texture = fade
	_list_fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_list_fade.stretch_mode = TextureRect.STRETCH_SCALE
	_list_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_fade.position = Vector2(_list.position.x, _grid_bottom - 12.0)
	_list_fade.size = Vector2(_list.size.x, 12.0)
	_pratos.add_child(_list_fade)


## Estação de fazer coisas: sempre 3 colunas (o nome que não cabe em uma linha de 12 px passa para a segunda).
func _craft_columns(_grid_w: float) -> int:
	return 3


## Uma linha da lista de pratos: receita fixa do fogão (`kind: recipe`, id = a receita) ou prato do motor já descoberto
## (`kind: dish`, id = "k_<tipo>_<ingredientes>"). Tem item de saída, nome, tempo, estrelas reais (0 = nunca feito), trancado,
## tipo (categoria), ingredientes que pagam, motivo de não dar (`error`) e se é "Para crescer".
func _entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var foods := StationTray.growth_foods()
	for id in StationTray.recipe_ids(station_id, _focus):
		if crafting and (Database.recipes[id].has("output_rod") or Database.recipes[id].has("output_piece")) and GameState.cook_many_error(id, 1) == "Você já tem":
			continue  # a vara que o jogador já tem some da lista
		result.append(_recipe_entry(id, foods))
	if crafting:
		return result
	for known: Dictionary in GameState.known_dishes():
		if GameState.dish_recipe_match(str(known.type), GameState.dish_inputs(known.ingredients)) != "":
			continue  # a receita fixa equivalente já tem o seu cartão
		result.append(_dish_entry(known, foods))
	return result


func _recipe_entry(id: String, foods: Array[String]) -> Dictionary:
	var recipe: Dictionary = Database.recipes[id]
	var output: String = Database.recipe_output(recipe)
	var title := Database.item_name(output)
	if crafting and int(recipe.get("qty", 1)) > 1:
		title += " ×%d" % int(recipe.qty)  # duas receitas que dão o mesmo item ficam diferentes (Tábua × Tábua ×3)
	return {"id": id, "kind": "recipe", "output": output, "name": title, "seconds": int(float(recipe.get("seconds", 60)) * float(GameState.recipe_mastery("recipe:" + id).time)),
		"stars": GameState.recipe_stars(id), "locked": GameState.content_error("recipe", id, recipe) != "",
		"type": _craft_kind(output) if crafting else str(recipe.get("dish_type", "")), "inputs": GameState.recipe_inputs(id), "error": GameState.cook_many_error(id, 1),
		"grow": output in foods, "effect": str(recipe.get("effect", ""))}


func _dish_entry(known: Dictionary, foods: Array[String]) -> Dictionary:
	var groups := GameState.growth_pending_groups()
	var ingredients: Array = known.ingredients
	var type := str(known.type)
	var output := DishRules.make_id(type, ingredients, 1)
	Database.ensure_dish(output)
	var counts := DishRules.counts_as(type, ingredients)
	return {"id": "k_%s_%s" % [type, "+".join(PackedStringArray(ingredients))], "kind": "dish", "key": str(known.key), "output": output,
		"name": DishRules.name_of(type, ingredients), "seconds": int(float(DishRules.type_def(type).get("seconds", 60)) * float(GameState.recipe_mastery(str(known.key)).time)), "stars": int(known.stars),
		"locked": false, "type": type, "inputs": GameState.dish_inputs(ingredients), "error": GameState.cook_known_dish_error(str(known.key)),
		"grow": output in foods or (counts != "" and counts in foods) or GameState.dish_serves_groups(type, ingredients, groups)}


## Prato já conhecido (linha de `CookInvent.known_of`) como entrada da tábua: a receita fixa equivalente (`cook_many`) ou o prato do
## motor (`cook_known_dish`), o mesmo caminho dos cartões da aba Pratos.
func known_entry(row: Dictionary) -> Dictionary:
	var recipe := str(row.get("recipe", ""))
	var type := str(row.type)
	if recipe == "":
		recipe = GameState.dish_recipe_match(type, GameState.dish_inputs(row.ingredients))
	if recipe != "":
		return _recipe_entry(recipe, StationTray.growth_foods())
	return _dish_entry(row.merged({"stars": GameState.dish_stars(type, row.ingredients)}), StationTray.growth_foods())


func _entry(id: String) -> Dictionary:
	for entry: Dictionary in _entries():
		if str(entry.id) == id:
			return entry
	return {}


## Categoria (tipo de prato; receita sem tipo = Outros) e filtro aplicados.
func _filtered_entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Dictionary in _entries():
		if category != "all" and (str(entry.type) if str(entry.type) != "" else "other") != category:
			continue
		match filter:
			"can":
				if str(entry.error) != "":
					continue
			"tiro":
				if not bool(entry.grow):
					continue
		result.append(entry)
	return result


## Refaz os cartões só quando a lista mudou (filtro, ordem, trancas ou estrelas): a rolagem e a escolha ficam.
func _refresh_list() -> void:
	if _list == null:
		return
	var entries := _filtered_entries()
	if not crafting:
		entries = _frozen_order(entries)
		_variants = _variant_items(_entries())
	var key := ""
	for entry: Dictionary in entries:
		key += "%s%s%d%s%s;" % [entry.id, "L" if bool(entry.locked) else "", int(entry.stars), "G" if bool(entry.grow) else "", "E" if str(entry.error) != "" else ""]
	if key == _list_key:
		return
	_list_key = key
	for child in _list.content.get_children():
		_list.content.remove_child(child)
		child.queue_free()
	_dish_nodes.clear()
	for i in entries.size():
		var card := _dish_card(entries[i])
		card.position = Vector2(4.0 + (i % _cols) * (_card_w + _gap), 4.0 + (i / _cols) * (_card_h + _gap))
		_list.content.add_child(card)
		_dish_nodes[str(entries[i].id)] = card
	var rows := int(ceil(entries.size() / float(_cols)))
	_list.content.size = Vector2(_list.size.x, 4.0 + rows * (_card_h + _gap) - (_gap if rows > 0 else 0.0) + 4.0)
	if entries.is_empty():
		var empty := CookV2.txt(_list.content, "Nenhum prato aqui", Rect2(4, 20, _list.size.x - 8.0, 20), 13, CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, Color(0, 0, 0, 0), 0, "ListEmpty")
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.move_to(_list.offset)
	_sync_bar()


## Ordem dos cartões do fogão: liberados antes dos trancados; em cada parte "Para crescer", depois o que dá para fazer, depois o
## resto (ordem original no empate). Calculada ao abrir e ao trocar tipo/filtro e CONGELADA até lá (cozinhar não embaralha os
## cartões debaixo do dedo); um prato novo entra no lugar dele e quem saiu do filtro volta para onde estava.
func _frozen_order(entries: Array[Dictionary]) -> Array[Dictionary]:
	var ranked: Array = []
	for i in entries.size():
		var entry := entries[i]
		var rank := 0 if bool(entry.grow) else (1 if str(entry.error) == "" else 2)
		if bool(entry.locked):
			rank += 10
		ranked.append([rank, i, str(entry.id)])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	var key := "%s|%s" % [category, filter]
	if key != _order_key:
		_order_key = key
		_order.clear()
	var previous := ""
	for item: Array in ranked:
		var id: String = item[2]
		if id not in _order:
			_order.insert(_order.find(previous) + 1 if previous != "" else 0, id)
		previous = id
	var by_id := {}
	for entry: Dictionary in entries:
		by_id[str(entry.id)] = entry
	var result: Array[Dictionary] = []
	for id: String in _order:
		if by_id.has(id):
			result.append(by_id[id])
	return result


## Pratos com o mesmo nome (Ensopado de peixe de carpa, pacu, tambaqui): o primeiro ingrediente que não é comum a todos eles.
func _variant_items(entries: Array[Dictionary]) -> Dictionary:
	var groups := {}
	for entry: Dictionary in entries:
		var list: Array = groups.get(str(entry.name), [])
		list.append(entry)
		groups[str(entry.name)] = list
	var result := {}
	for list: Array in groups.values():
		if list.size() < 2:
			continue
		for entry: Dictionary in list:
			for item_id: String in entry.inputs:
				var in_all := list.all(func(other: Dictionary) -> bool: return (other.inputs as Dictionary).has(item_id))
				if not in_all:
					result[str(entry.id)] = item_id
					break
	return result


## Selo "Para crescer": pílula verde pequena (desenhada por código) nos pratos que o próximo crescimento pede.
static func grow_badge(pos: Vector2, width: float, name_text: String = "GrowBadge") -> Control:
	var panel := Panel.new()
	panel.name = name_text
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = pos
	panel.size = Vector2(width, 15)
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.GO
	style.set_corner_radius_all(8)
	style.border_color = Palette.WOOD_CREAM
	style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", style)
	CookV2.txt(panel, "Para crescer", Rect2(0, 0, width, 15), 10, Palette.WOOD_CREAM, HORIZONTAL_ALIGNMENT_CENTER, 8)
	return panel


## Cartão de prato (igual para todos): prato, nome, estrelas (esq.), relógio + tempo (dir.), ✓ (dá para fazer) ou ! no canto e,
## se vale, o selo "Para crescer". Escolhido × normal só troca a peça do fundo.
func _dish_card(entry: Dictionary) -> Control:
	if not crafting:
		return _compact_card(entry)
	var id := str(entry.id)
	var cw := _card_w
	var card := _plain("Dish_" + id, Vector2.ZERO, Vector2(cw, _card_h))
	var body := _plain("Body", Vector2.ZERO, card.size)
	card.add_child(body)
	_card_art(body, cw, id == selected)
	var compact := _cols == 3
	CookV2.item(body, str(entry.output), Vector2(cw / 2.0, 18.0 if compact else 26.0), 30.0 if compact else 40.0, "Picture")
	CookV2.txt(body, str(entry.name), Rect2(6, 33 if compact else 48, cw - 12.0, 28 if compact else 18), 12, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 12 if compact else 9, 2 if compact else 1, Color(0, 0, 0, 0), 0, "Name")
	var time_text := TimeText.short(int(entry.seconds))
	if compact:
		var tw := CookPanel.text_width(time_text, 12)
		var left := (cw - (15.0 + tw)) / 2.0
		CookV2.clock(body, Vector2(left, _card_h - 19.0), 12.0)
		CookV2.at(body, time_text, left + 15.0, _card_h - 13.0, 12, CookV2.INK, "l", 12, tw + 8.0, Color(0, 0, 0, 0), 0, "Time")
	else:
		var time_width := CookPanel.text_width(time_text, 11)
		CookV2.clock(body, Vector2(cw - 9.0 - time_width - 15.0, _card_h - 20.0), 12.0)
		CookV2.at(body, time_text, cw - 9.0, _card_h - 14.0, 11, CookV2.INK, "r", 9, time_width + 8.0, Color(0, 0, 0, 0), 0, "Time")
	if bool(entry.locked):
		body.modulate.a = 0.55
		var lock := CookV2.file_texture(HomeUi.DIR + "farm_lock.png")
		CookV2.picture(card, lock, Vector2(cw - 17.0, 17.0), Vector2(20, 20.0 * lock.get_height() / lock.get_width()), "LockIcon")
	else:
		var badge := CookV2.contained(card, "check" if str(entry.error) == "" else "alert", Vector2(cw - 17.0, 17.0), 20.0, "Badge")
		badge.set_meta("ok", str(entry.error) == "")
	if bool(entry.grow):
		card.add_child(grow_badge(Vector2(6, 0), 66.0))
	card.set_meta("selected", id == selected)
	card.set_meta("on_tap", _select_dish.bind(id))
	return card


## Cartão do fogão (3 colunas, 93×90): comida, nome em até 2 linhas de 12 px (os nomes compridos do Inventar ganham a 3ª e a 4ª
## com a comida menor: nunca encolhem nem são cortados), estrelas à esquerda e tempo à direita (sem lugar, o relógio sai),
## selo de 18 px ✓/!/cadeado à direita e a patinha "Para crescer" à esquerda.
func _compact_card(entry: Dictionary) -> Control:
	var id := str(entry.id)
	var cw := _card_w
	var card := _plain("Dish_" + id, Vector2.ZERO, Vector2(cw, _card_h))
	var body := _plain("Body", Vector2.ZERO, card.size)
	card.add_child(body)
	_card_art(body, cw, id == selected)
	var name_w := cw - COMPACT_PAD * 2.0
	var lines := clampi(CookV2.line_count(str(entry.name), name_w, 12), 1, 4)
	# [lado da comida, meio da comida, topo do nome, altura do nome, entrelinha, meio da linha de baixo]
	var plan: Array = [40.0, 25.0, 45.0, 30.0, 0, 81.0]
	if lines == 3:
		plan = [30.0, 19.0, 34.0, 43.0, -1, 82.0]
	elif lines >= 4:
		plan = [23.0, 15.0, 26.0, 52.0, -3, 83.0]
	var food := float(plan[0])
	CookV2.item(body, str(entry.output), Vector2(cw / 2.0, float(plan[1])), food, "Picture")
	if _variants.has(id):
		CookV2.item(body, str(_variants[id]), Vector2(cw / 2.0 + food / 2.0 + 8.0, float(plan[1]) + food / 2.0 - 8.0), 20.0, "Variant")
	var title := CookV2.txt(body, str(entry.name), Rect2(COMPACT_PAD, float(plan[2]), name_w, float(plan[3])), 12, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 12, maxi(2, lines), Color(0, 0, 0, 0), 0, "Name")
	title.add_theme_constant_override("line_spacing", int(plan[4]))
	var row_y := float(plan[5])
	var stars := CookV2.stars(body, int(entry.stars), Vector2(7, row_y - 5.0), 10.0)
	var time_text := TimeText.short(int(entry.seconds))
	var time_w := CookPanel.text_width(time_text, 11)
	CookV2.at(body, time_text, cw - 7.0, row_y, 11, CookV2.INK, "r", 11, time_w + 2.0, Color(0, 0, 0, 0), 0, "Time")
	var clock_w := 11.0 * CookPanel.tex("clock").get_width() / CookPanel.tex("clock").get_height()
	var clock_x := cw - 7.0 - time_w - 2.0 - clock_w
	if clock_x >= stars.position.x + stars.size.x + 2.0:
		CookV2.clock(body, Vector2(clock_x, row_y - 5.5), 11.0)
	var corner := Vector2(cw - 13.0, 13.0)
	if bool(entry.locked):
		body.modulate.a = 0.55
		var lock := CookV2.file_texture(HomeUi.DIR + "farm_lock.png")
		CookV2.picture(card, lock, corner, Vector2(15, 15.0 * lock.get_height() / lock.get_width()), "LockIcon")
	else:
		var badge := CookV2.contained(card, "check" if str(entry.error) == "" else "alert", corner, 18.0, "Badge")
		badge.set_meta("ok", str(entry.error) == "")
	if bool(entry.grow):
		CookV2.paw_badge(card, Vector2(13.0, 13.0), 18.0)
	card.set_meta("selected", id == selected)
	card.set_meta("on_tap", _select_dish.bind(id))
	return card


func _card_art(body: Control, width: float, on: bool) -> void:
	var old := body.get_node_or_null("Art")
	if old != null:
		body.remove_child(old)
		old.queue_free()
	var art := CookV2.box(body, "card_on" if on else "card", Rect2(0, 0, width, _card_h), 40, 0.30, "Art")
	body.move_child(art, 0)


func _select_dish(id: String) -> void:
	selected = id
	_update_selection()
	_refresh_detail()
	if _dish_nodes.has(id):
		Padlock.swing_inside(_dish_nodes[id])


func _update_selection() -> void:
	for id: String in _dish_nodes:
		var card: Control = _dish_nodes[id]
		var on := id == selected
		if bool(card.get_meta("selected", false)) != on:
			card.set_meta("selected", on)
			_card_art(card.get_node("Body") as Control, _card_w, on)


func _scroll_to_selected() -> void:
	if not is_instance_valid(_list) or not _dish_nodes.has(selected):
		return
	var card: Control = _dish_nodes[selected]
	_list.scroll_to_show(Rect2(card.position, card.size))


# --- Barra de rolagem própria (faixa de 14 px à direita da grade) ------------------------------

func _build_bar() -> void:
	var g := geo
	_lane_x = g.ix1 - LANE / 2.0
	_track_top = _grid_top + 13.0
	_track_bottom = _grid_bottom - 13.0
	_bar = _plain("DishScrollBar", Vector2.ZERO, size)
	_pratos.add_child(_bar)
	var up := _plain("Up", Vector2(_lane_x - 6.0, _grid_top - 1.0), Vector2(12, 12))
	_bar.add_child(up)
	CookV2.contained(up, "scroll_up", Vector2(6, 6), 12.0, "Art")
	CookPanel.widen(up, Vector4(6, 16, 6, 16), func() -> void: _list.scroll_to(_list.offset - (_card_h + _gap))).set_meta("lane_hit", true)
	var down := _plain("Down", Vector2(_lane_x - 6.0, _grid_bottom - 11.0), Vector2(12, 12))
	_bar.add_child(down)
	CookV2.contained(down, "scroll_down", Vector2(6, 6), 12.0, "Art")
	CookPanel.widen(down, Vector4(6, 16, 6, 16), func() -> void: _list.scroll_to(_list.offset + (_card_h + _gap))).set_meta("lane_hit", true)
	CookV2.box(_bar, "scroll_track", Rect2(_lane_x - 5.0, _track_top, 10.0, _track_bottom - _track_top), 30, 10.0 / 59.0, "Track")
	_thumb = CookV2.box(_bar, "scroll_thumb", Rect2(_lane_x - 3.5, _track_top + 2.0, 7.0, 30.0), 26, 7.0 / 51.0, "Thumb")
	_thumb_hit = _plain("ThumbHit", Vector2(_lane_x - 3.5, _track_top + 2.0), Vector2(7, 30))
	_bar.add_child(_thumb_hit)
	CookPanel.widen(_thumb_hit, Vector4(8, 0, 8, 0), Callable(), _on_thumb_input).set_meta("lane_hit", true)


func _sync_bar() -> void:
	if _thumb == null or _list == null:
		return
	var travel := _track_bottom - _track_top - 4.0
	var content := maxf(_list.content_length(), 1.0)
	var view := _list.view_length()
	var height := travel if content <= view else clampf(travel * view / content, 30.0, travel)
	var share := 0.0 if _list.max_offset() <= 0.0 else _list.offset / _list.max_offset()
	var top := _track_top + 2.0 + (travel - height) * share
	CookV2.place(_thumb, Rect2(_lane_x - 3.5, top, 7.0, height))
	_thumb_hit.position = Vector2(_lane_x - 3.5, top)
	_thumb_hit.size = Vector2(7.0, height)
	var scrolls := _list.max_offset() > 0.0
	_thumb.visible = scrolls
	_thumb_hit.visible = scrolls
	_list_fade.visible = _list.max_offset() - _list.offset > 1.0


func _on_thumb_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_thumb_drag = button.pressed
		_thumb_hit.accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _thumb_drag:
		var travel := _track_bottom - _track_top - 4.0 - _thumb_hit.size.y
		if travel > 0.0:
			_list.scroll_to(_list.offset + motion.relative.y * _list.max_offset() / travel, false)
		_thumb_hit.accept_event()


# --- Fila (4 espaços) --------------------------------------------------------------------

func _build_queue() -> void:
	var g := geo
	CookV2.box(_layer, "shelf", g.shelf, [44, 24, 44, 60], g.shelf_k, "Shelf")
	_slots = _plain("Slots", Vector2.ZERO, size)
	_layer.add_child(_slots)


## Estado de cada espaço pela fila, como a bandeja de madeira: vazio, na fila, produzindo, pronto ou fechado (compra).
func _slot_states() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var target := GameState.station(station_id)
	var now := GameState.now()
	for i in GameState.station_slots(station_id):
		if i >= target.queue.size():
			result.append({"state": "free"})
			continue
		var entry: Dictionary = target.queue[i]
		var seconds := Database.entry_seconds(entry)
		var remaining := float(entry["ready_at"]) - now
		var info := {"output": Database.entry_output(entry), "seconds": seconds, "ready_at": float(entry["ready_at"])}
		if remaining <= 0.0:
			info["state"] = "ready"
		elif remaining > seconds:
			info["state"] = "queued"
		else:
			info["state"] = "busy"
		result.append(info)
	for upgrade_id: String in GameState.pending_slot_upgrades(station_id):
		result.append({"state": "locked", "upgrade": upgrade_id})
	return result


func _refresh_slots() -> void:
	if _slots == null:
		return
	var states := _slot_states()
	var key := ""
	for info in states:
		key += "%s:%s:%s;" % [info.state, info.get("output", ""), info.get("upgrade", "")]
	if key == _slot_key:
		return
	_slot_key = key
	for child in _slots.get_children():
		_slots.remove_child(child)
		child.queue_free()
	for i in mini(states.size(), geo.slot_xs.size()):
		states[i]["next"] = states[i].state == "locked" and (i == 0 or states[i - 1].state != "locked")
		var slot := _slot_card(i, states[i])
		_slots.add_child(slot)
		if i == _pop_slot and slot.has_node("Dish"):
			Motion.pop_in(slot.get_node("Dish"))
	_pop_slot = -1


## Espaço da fila (um só jeito de montar os estados): peça do fundo, prato/anel no alto e o texto na MESMA linha nos quatro.
func _slot_card(index: int, info: Dictionary) -> Control:
	var g := geo
	var state: String = info.state
	var card := _plain("Slot_%d" % index, Vector2(g.slot_xs[index], g.slot_y), Vector2(g.slot, g.slot))
	card.set_meta("state", state)
	var piece := "slot_free" if state == "free" else ("slot_locked" if state == "locked" else "slot")
	CookV2.square(card, piece, Vector2.ZERO, g.slot, "Art")
	var center_x := g.slot / 2.0
	var label_y := g.slot - (9.5 if g.compact else 12.0)
	var picture_y := 18.0 if g.compact else 21.0
	var ring_d := 28.0 if g.compact else 32.0
	match state:
		"ready":
			CookV2.item(card, str(info.output), Vector2(center_x, picture_y), 26.0 if g.compact else 30.0, "Dish")
			var pill := Vector2(42.0, 13.0) if g.compact else Vector2(46.0, 15.0)
			CookV2.box(card, "ready_pill", Rect2(center_x - pill.x / 2.0, label_y - pill.y / 2.0, pill.x, pill.y), 30, pill.y / 66.0, "ReadyBadge")
			_slot_label(card, "Pronto!", CookV2.WHITE, label_y, 40.0)
			CookPanel.tappable(card, _collect_from.bind(card))
		"busy", "queued":
			var ring := RingProgress.new()
			ring.name = "Ring"
			ring.thickness = 3.5 if g.compact else 4.0
			ring.color = ORANGE
			ring.track = RING_TRACK
			ring.custom_minimum_size = Vector2.ZERO
			ring.size = Vector2(ring_d, ring_d)
			ring.position = Vector2(center_x - ring_d / 2.0, picture_y - ring_d / 2.0)
			card.add_child(ring)
			var dish := CookV2.item(card, str(info.output), Vector2(center_x, picture_y), 19.0 if g.compact else 22.0, "Dish")
			if state == "queued":
				dish.modulate.a = 0.55
			_slot_label(card, "", CookV2.INK, label_y, g.slot - (6.0 if g.compact else 10.0))
			card.set_meta("ready_at", float(info.ready_at))
			card.set_meta("seconds", float(info.seconds))
			_update_busy(card)
			CookPanel.tappable(card, _busy_tap.bind(card))
		"locked":
			# Só o próximo que dá para abrir se mexe sozinho; os outros esperam quietos.
			Padlock.put(card, Vector2(center_x, g.slot * 0.48), g.slot * 0.42).alive = bool(info.get("next", false))
			if not g.compact:  # no fogão o cadeado da própria peça basta
				_slot_label(card, "Ampliar", CookV2.INK_SOFT, label_y, g.slot - 10.0)
			CookPanel.tappable(card, _open_upgrade.bind(str(info.upgrade), card))
		_:
			if not g.compact:  # idem para o "+"
				_slot_label(card, "Livre", CookV2.INK_SOFT, label_y, g.slot - 10.0)
	return card


## Texto da base do espaço da fila: caixa baixa centrada na linha `y`, bem dentro da borda desenhada.
func _slot_label(card: Control, value: String, color: Color, y: float, width: float) -> Label:
	var compact := geo.compact
	var px := 11 if compact else 10
	var label := CookV2.txt(card, value, Rect2(card.size.x / 2.0 - width / 2.0, y - 6.5, width, 12.0), px, color, HORIZONTAL_ALIGNMENT_CENTER, 11 if compact else 8, 1, Color(0, 0, 0, 0), 0, "Time")
	return label


## Anel e tempo restante, em cima do que já existe (sem refazer o painel).
func _update_busy(card: Control) -> void:
	var seconds := float(card.get_meta("seconds"))
	var remaining := float(card.get_meta("ready_at")) - GameState.now()
	var ring := card.get_node("Ring") as RingProgress
	var time := card.get_node("Time") as Label
	if str(card.get_meta("state")) == "queued":
		ring.progress = 0.0
		time.text = TimeText.short(int(seconds))
	else:
		ring.progress = clampf(1.0 - remaining / maxf(1.0, seconds), 0.0, 1.0)
		time.text = TimeText.short(int(ceil(maxf(0.0, remaining))))


func _collect_from(card: Control) -> void:
	var origin := card.get_global_transform_with_canvas() * (card.size / 2.0)
	var got := GameState.collect(station_id)
	if not got.is_empty():
		Events.items_gained.emit(got, 0, origin)


func _busy_tap(card: Control) -> void:
	var remaining := int(ceil(float(card.get_meta("ready_at")) - GameState.now()))
	if str(card.get_meta("state")) == "busy":
		Events.toast_requested.emit("Faltam %s" % TimeText.short(maxi(remaining, 0)))
	else:
		Events.toast_requested.emit("Espera a vez na fila")


## Espaço fechado: o balão da compra aponta para ele, sem sair da cozinha.
func _open_upgrade(upgrade_id: String, card: Control) -> void:
	if BuyBalloon.open(upgrade_id, card) != null:
		return
	var data: Dictionary = Database.progression.upgrades[upgrade_id]
	Events.sheet_requested.emit(str(data.name), ProgressionUi.purchase(upgrade_id))


# --- Tábua do prato escolhido -----------------------------------------------------------

func _detail_error(id: String) -> String:
	return str(_entry(id).get("error", "Receita desconhecida"))


func _refresh_detail() -> void:
	if _detail == null:
		return
	var key := "%s|%s" % [selected, _detail_inputs_key()]
	if key == _detail_key:
		return
	_detail_key = key
	for child in _detail.get_children():
		_detail.remove_child(child)
		child.queue_free()
	var g := geo
	var entry := _entry(selected) if selected != "" else {}
	if crafting:
		_build_craft_detail(entry)
		_update_stage()
		return
	if entry.is_empty():
		_build_empty_detail()
		_buttons(true, true)
		return
	build_dish_board(_detail, entry, "DetailName")
	if crafting:
		_buttons(str(entry.error) != "", GameState.cook_max(str(entry.id)) < 2)
	else:
		_buttons(str(entry.error) != "" or together_first(), str(entry.error) != "")


func _build_empty_detail() -> void:
	var g := geo
	var side := 46.0 if g.compact else 48.0
	var name_left := g.px0 + side + 7.0
	var empty := _plain("DetailEmpty", Vector2.ZERO, size)
	_detail.add_child(empty)
	CookV2.box(empty, "ingredient", Rect2(g.px0, g.py, side, side), 30, 0.2, "Frame")
	var bowl := CookV2.tex("mystery_bowl")
	CookV2.picture(empty, bowl, Vector2(g.px0 + side / 2.0, g.py + side / 2.0), Vector2(side - 10.0, (side - 10.0) * bowl.get_height() / bowl.get_width()), "Bowl")
	CookV2.at(empty, "Escolha o que fazer" if crafting else "Escolha um prato", name_left, g.py + 12.0, 13, CookV2.INK, "l", 11, g.px1 - name_left, Color(0, 0, 0, 0), 0, "Hint")
	CookV2.at(empty, "Toque num item da lista." if crafting else "Toque num prato da lista.", name_left, g.py + 30.0, 11, CookV2.INK_SOFT, "l", 11, g.px1 - name_left)


## Parte de cima da tábua de um prato (a mesma nas duas abas): quadro com a comida, nome, tempo e os cartões de ingrediente à
## direita. `with_stars` (aba Inventar) põe as estrelas na linha do tempo; se o nome não cabe em 2 linhas ao lado de 3
## ingredientes, o quadro sai (a comida já está escolhida na bandeja) para o nome, o tempo e as estrelas não serem cortados.
func build_dish_board(parent: Control, entry: Dictionary, name_node: String, with_stars: bool = false) -> void:
	var g := geo
	var side := 46.0 if g.compact else 48.0
	var name_left := g.px0 + side + 7.0
	var ids: Array = entry.inputs.keys()
	var shown := mini(3, ids.size())
	var card_side := 46.0 if g.compact else 50.0
	var right_left := g.px1 - shown * card_side - maxi(shown - 1, 0) * 5.0
	var name_width := (right_left if shown > 0 else g.px1) - 6.0 - name_left
	# O nome nunca passa de 2 linhas a menos de 11 px; se nem assim cabe em 2 linhas, ganha a 3ª e a linha do tempo sai.
	var font := HomeUi.theme(11, CookV2.INK).default_font
	var fits := func(width: float) -> bool:
		return font.get_multiline_string_size(str(entry.name), HORIZONTAL_ALIGNMENT_LEFT, width, 11).y <= 2.0 * font.get_height(11) + 1.0
	var two_lines: bool = fits.call(name_width)
	var framed := true
	if with_stars and not two_lines:
		framed = false
		name_left = g.px0
		name_width = (right_left if shown > 0 else g.px1) - 6.0 - name_left
		two_lines = fits.call(name_width)
	if framed:
		var frame := CookV2.box(parent, "ingredient", Rect2(g.px0, g.py, side, side), 30, 0.2, "DetailFrame")
		frame.set_meta("kind", "picture")
		CookV2.item(parent, str(entry.output), Vector2(g.px0 + side / 2.0, g.py + side / 2.0), side - 10.0, "DetailPicture")
		if bool(entry.grow):
			if g.compact:
				CookV2.paw_badge(parent, Vector2(g.px0 + 4.0, g.py + 4.0), 18.0, "DetailGrowBadge")
			else:
				parent.add_child(grow_badge(Vector2(g.px0 - 1.0, g.py - 7.0), 56.0, "DetailGrowBadge"))
	var title := CookV2.txt(parent, str(entry.name), Rect2(name_left, g.py + 1.0, name_width, 32 if two_lines else side), 13, CookV2.INK, HORIZONTAL_ALIGNMENT_LEFT, 11, 2 if two_lines else 3, Color(0, 0, 0, 0), 0, name_node)
	title.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if two_lines:
		var time_text := TimeText.short(int(entry.seconds))
		var stars: TextureRect = null
		if with_stars:
			stars = CookV2.stars(parent, int(entry.stars), Vector2(name_left, g.py + side - 12.0), 10.0, "InvStars")
		var clock_room := 16.0
		if stars != null and clock_room + CookPanel.text_width(time_text, 11) + 6.0 + stars.size.x > name_width:
			clock_room = 0.0
		if clock_room > 0.0:
			CookV2.clock(parent, Vector2(name_left, g.py + side - 13.0), 12.0)
		CookV2.at(parent, time_text, name_left + clock_room, g.py + side - 7.0, 11, CookV2.INK, "l", 11, 0.0, Color(0, 0, 0, 0), 0, "DetailTime")
		if stars != null:
			stars.position.x = name_left + clock_room + CookPanel.text_width(time_text, 11) + 6.0
	for n in shown:
		parent.add_child(_ingredient_card(str(ids[n]), int(entry.inputs[ids[n]]), Vector2(right_left + n * (card_side + 5.0), g.py), card_side))


## Tábua de uma linha das estações de fazer coisas: ingredientes à esquerda (nome, tempo e item estão na plaquinha da cena) e os
## dois botões à direita, "Fazer" (verde) e "Fazer ×N" (amarelo).
func _build_craft_detail(entry: Dictionary) -> void:
	var g := geo
	# Três ingredientes (a vara de molinete) não cabem ao lado de dois botões largos: cartões em 80% e botões estreitos.
	var compact := entry.has("inputs") and (entry.inputs as Dictionary).size() >= 3
	var buttons_w := 2.0 * (CRAFT_BTN_W_COMPACT if compact else CRAFT_BTN_W) + 8.0
	var left_limit := g.px1 - buttons_w - 8.0
	if entry.is_empty():
		var empty := _plain("DetailEmpty", Vector2.ZERO, size)
		_detail.add_child(empty)
		var hint := CookV2.txt(empty, "Escolha o que fazer", Rect2(g.px0, g.py, left_limit - g.px0, 48), 13, CookV2.INK, HORIZONTAL_ALIGNMENT_LEFT, 12, 2, Color(0, 0, 0, 0), 0, "Hint")
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_buttons(true, true)
		return
	var ids: Array = entry.inputs.keys()
	var shown := mini(3, ids.size())
	var pitch := 44.0 if compact else 55.0
	for n in shown:
		var card := _ingredient_card(str(ids[n]), int(entry.inputs[ids[n]]), Vector2(g.px0 + n * pitch, g.py))
		if compact:
			card.scale = Vector2(0.84, 0.84)
		_detail.add_child(card)
	# Item único (a vara de pesca) não tem "Fazer ×N".
	var single: bool = Database.recipes.get(str(entry.id), {}).has("output_rod") or Database.recipes.get(str(entry.id), {}).has("output_piece")
	_buttons(str(entry.error) != "", GameState.cook_max(str(entry.id)) < 2, compact, single)


## Os dois botões da tábua. `queue_locked`/`together_locked` = peça apagada (o toque diz o motivo).
func _buttons(queue_locked: bool, together_locked: bool, compact: bool = false, single: bool = false) -> void:
	var g := geo
	if crafting:
		var many := GameState.cook_max(selected) if selected != "" else 0
		var button_w := CRAFT_BTN_W_COMPACT if compact else CRAFT_BTN_W
		var all_text := "Fazer ×%d" % many if many >= 2 else "Fazer ×2"
		if single:
			var only := CookV2.two_buttons(_detail, g.px1 - (2.0 * button_w + 8.0), g.px1, g.btn_y,
				{"name": "QueueButton", "text": "Fazer", "locked": queue_locked, "action": _queue_selected},
				{"name": "MakeAllButton", "text": "", "locked": true, "action": func() -> void: pass})
			only[0].set_meta("locked", queue_locked)
			only[0].position.x += button_w + 8.0  # sozinho, encostado à direita da tábua
			_detail.remove_child(only[1])
			only[1].queue_free()
			return
		var craft := CookV2.two_buttons(_detail, g.px1 - (2.0 * button_w + 8.0), g.px1, g.btn_y,
			{"name": "QueueButton", "text": "Fazer", "locked": queue_locked, "action": _queue_selected},
			{"name": "MakeAllButton", "text": all_text.trim_prefix("Fazer ") if compact else all_text, "locked": together_locked, "action": _make_all})
		craft[0].set_meta("locked", queue_locked)
		craft[1].set_meta("locked", together_locked)
		return
	board_buttons(_detail, {"name": "QueueButton", "locked": queue_locked, "action": _queue_selected},
		{"name": "TogetherButton", "locked": together_locked, "action": _together_selected})


## Os dois botões grandes da tábua do fogão ("Colocar na fila" e "Cozinhar junto"); cada dicionário traz nome, trancado e ação.
func board_buttons(parent: Control, queue: Dictionary, together: Dictionary) -> void:
	var g := geo
	var pair := CookV2.two_buttons(parent, g.px0, g.px1, g.btn_y,
		queue.merged({"text": "Colocar na fila", "icon": "hat"}),
		together.merged({"text": "Cozinhar junto", "icon": "heart"}), g.btn_h)
	pair[0].set_meta("locked", bool(queue.locked))
	pair[1].set_meta("locked", bool(together.locked))


## Parte do estado que muda o detalhe sem mudar a escolha: o que tem na mochila dos ingredientes e se dá para fazer.
func _detail_inputs_key() -> String:
	var entry := _entry(selected) if selected != "" else {}
	if entry.is_empty():
		return ""
	var key := str(entry.error) + "|%d|%s|%s|%d" % [int(entry.stars), "G" if bool(entry.grow) else "", "T" if together_first() else "", GameState.cook_max(str(entry.id)) if crafting else 0]
	var inputs: Dictionary = entry.inputs
	for item_id: String in inputs:
		key += "|%s:%d" % [item_id, GameState.inventory.count(item_id)]
	return key


## Cartão de ingrediente (50 px; 46 no fogão): ícone no alto e pílula verde (tem) ou vermelha (falta) com "tem/precisa".
func _ingredient_card(item_id: String, need: int, pos: Vector2, side: float = 50.0) -> Control:
	var have := GameState.inventory.count(item_id)
	var ok := have >= need
	var card := _plain("Ingredient_" + item_id, pos, Vector2(side, side))
	card.set_meta("ok", ok)
	CookV2.box(card, "ingredient", Rect2(0, 0, side, side), 30, 0.2, "Art")
	CookV2.item(card, item_id, Vector2(side / 2.0, side / 2.0 - 6.0), side - 22.0, "Icon")
	var pill_w := side - 10.0
	CookV2.box(card, "pill_ok" if ok else "pill_missing", Rect2((side - pill_w) / 2.0, side - 17.0, pill_w, 14), 34, 14.0 / 75.0, "Pill")
	CookV2.at(card, "%d/%d" % [have, need], side / 2.0, side - 10.0, 11, CookV2.WHITE, "c", 11, pill_w - 2.0, Color(0, 0, 0, 0), 0, "Count")
	CookPanel.tappable(card, TaskHelp.open.bind("item", item_id, need))
	return card


## Passo "Cozinhar junto" da história ainda aberto: a fila espera, o caminho é o minigame.
static func together_first() -> bool:
	var quest := "first_kitchen"
	return Database.quests.has(quest) and not GameState.progress.claimed_quests.has(quest) \
		and GameState.progress.current_main_quest() == quest


## "Cozinhar junto" do prato escolhido: abre o minigame (os ingredientes só saem no fim). Mesmos motivos do "Colocar na fila".
func _together_selected() -> void:
	var entry := _entry(selected) if selected != "" else {}
	if entry.is_empty():
		Events.toast_requested.emit("Escolha um prato")
		_shake("TogetherButton")
		return
	together_entry(entry, _detail, "TogetherButton")


## "Cozinhar junto" de uma entrada (cartão dos Pratos ou prato já inventado): abre o minigame ou diz o motivo.
func together_entry(entry: Dictionary, board: Control, button: String) -> String:
	var id := str(entry.id)
	var reason := str(entry.error)
	if reason != "":
		if str(entry.kind) == "recipe" and bool(entry.locked):
			TaskHelp.open("recipe", id, int(Database.recipes[id].get("qty", 1)))
			return reason
		Events.toast_requested.emit(reason)
		_shake(button, board)
		return reason
	var items: Array[String] = []
	var inputs: Dictionary = entry.inputs
	for item_id: String in inputs:
		for i in int(inputs[item_id]):
			items.append(item_id)
	var spec := {"name": str(entry.name), "output": str(entry.output), "items": items}
	if str(entry.kind) == "recipe":
		spec["mastery_key"] = "recipe:" + id
		spec["check"] = func() -> String: return GameState.cook_many_error(id, 1)
		spec["cook"] = func(stars: int, together: bool) -> String: return GameState.cook_many(id, 1, stars, together)
	else:
		var key := str(entry.key)
		var parsed := DishRules.parse_key(key.trim_prefix("dish:"))
		var picks: Array = GameState._expand_picks(GameState.dish_inputs(parsed.ingredients))
		spec["mastery_key"] = key
		spec["check"] = func() -> String: return GameState.cook_known_dish_error(key)
		spec["cook"] = func(stars: int, together: bool) -> String: return GameState.cook_dish(str(parsed.type), picks, stars, together)
	start_together(spec)
	return ""


func _shake(node_name: String, board: Control = null) -> void:
	var node := (board if board != null else _detail).get_node_or_null(node_name) as CanvasItem
	if node != null:
		Motion.shake(node)


## Abre o minigame por cima de tudo (filho da casca) e deixa a cozinha atualizar quando o prato entrar na fila.
func start_together(spec: Dictionary) -> CookTogether:
	if not Packs.has_all(["cozinha"]):
		PackGate.open(["cozinha"], start_together.bind(spec))  # volta por aqui: o HUD do fogão se ajusta
		return null
	var host: Node = _find_main()
	if host == null:
		host = room.get_tree().root
	var game := CookTogether.open(host, spec)
	_sync_hud()
	return game


## Estação de fazer coisas: todos os lotes que cabem (vagas livres × ingredientes) de uma vez.
func _make_all() -> void:
	var entry := _entry(selected) if selected != "" else {}
	if entry.is_empty():
		Events.toast_requested.emit("Escolha o que fazer")
		_shake("MakeAllButton")
		return
	var id := str(entry.id)
	if str(entry.error) != "":
		if bool(entry.locked):
			TaskHelp.open("recipe", id, int(Database.recipes[id].get("qty", 1)))
			return
		Events.toast_requested.emit(str(entry.error))
		_shake("MakeAllButton")
		return
	var many := GameState.cook_max(id)
	if many < 2:
		Events.toast_requested.emit("Só dá para fazer 1 agora" if many == 1 else "Não dá para fazer agora")
		_shake("MakeAllButton")
		return
	var slot_index := GameState.station(station_id).queue.size()
	_pop_slot = slot_index
	var failed := GameState.cook_many(id, many)
	if failed != "":
		_pop_slot = -1
		Events.toast_requested.emit(failed)
	else:
		_stage_done(slot_index, str(entry.output))


func _queue_selected() -> void:
	var entry := _entry(selected) if selected != "" else {}
	if entry.is_empty():
		Events.toast_requested.emit("Escolha o que fazer" if crafting else "Escolha um prato")
		_shake("QueueButton")
		return
	queue_entry(entry, _detail, "QueueButton", "TogetherButton")


## "Colocar na fila" de uma entrada (cartão dos Pratos ou prato já inventado): "" ou o motivo (que também vira aviso).
func queue_entry(entry: Dictionary, board: Control, button: String, together_button: String) -> String:
	var id := str(entry.id)
	var reason := str(entry.error)
	if not crafting and together_first():
		Events.toast_requested.emit("Na primeira papinha, cozinhe junto com a vovó!")
		var together := board.get_node_or_null(together_button) as CanvasItem
		if together != null:
			Motion.pulse(together)
		return "Na primeira papinha, cozinhe junto com a vovó!"
	if reason != "":
		if str(entry.kind) == "recipe" and bool(entry.locked):
			TaskHelp.open("recipe", id, int(Database.recipes[id].get("qty", 1)))
			return reason
		Events.toast_requested.emit(reason)
		_shake(button, board)
		return reason
	var slot_index := GameState.station(station_id).queue.size()
	_pop_slot = slot_index
	var failed := GameState.cook_many(id, 1) if str(entry.kind) == "recipe" else GameState.cook_known_dish(str(entry.key))
	if failed != "":
		_pop_slot = -1
		Events.toast_requested.emit(failed)
	elif crafting:
		_stage_done(slot_index, str(entry.output))
	return failed


# --- Atualização ------------------------------------------------------------------------

func _refresh_all() -> void:
	if _list == null:
		return
	_update_categories()
	_update_filters()
	_refresh_slots()
	_refresh_list()
	_update_selection()
	_refresh_detail()
	_sync_bar()


func _on_state_changed() -> void:
	if closing:
		return
	if _toggle != null and _invent_locked == GameState.invent_open():
		_style_toggle()
	_refresh_slots()
	_refresh_list()
	_refresh_detail()
	if _invent != null:
		_invent.on_state_changed()


func _process(delta: float) -> void:
	if closing:
		return
	# O Cozinhar junto esconde a tela de trás enquanto está aberto: o painel continua onde estava.
	var room_hidden := is_instance_valid(room) and not room.is_visible_in_tree() and CookTogether.current() == null
	if not is_instance_valid(room) or room_hidden or not GameState.has_upgrade(station_id) or _selector_open():
		close(true)
		return
	_sync_hud()
	_tick += delta
	if _tick < TICK:
		return
	_tick = 0.0
	_apply_layout()
	var flipped := false
	for card in _slots.get_children():
		if str(card.get_meta("state", "")) in ["busy", "queued"]:
			if float(card.get_meta("ready_at")) - GameState.now() <= 0.0:
				flipped = true
			else:
				_update_busy(card as Control)
	if flipped:
		_refresh_slots()


func _selector_open() -> bool:
	return _host != null and _host.has_method("is_map_open") and bool(_host.call("is_map_open")) \
		or _host != null and _host.has_method("is_traveling") and bool(_host.call("is_traveling"))
