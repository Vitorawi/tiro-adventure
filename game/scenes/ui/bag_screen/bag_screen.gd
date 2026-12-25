extends PanelContainer
## Aba Mochila: tudo o que você tem, por depósito. Tocar num item mostra o que ele faz, como conseguir, onde usar e o
## atalho para vender (SheetBuilder.item_detail). Casca v2 (a mesma das Missões): moldura do fogão com a placa "Mochila",
## o Livro de receitas numa bolinha no canto, a fileira de filtros fixa e a lista (`InventoryList`) rolando no resto.
## A geometria vem só do tamanho da tela e do topo da barra de abas (`CookV2.shell_geo`).

const FILTER_TOP := 2.0
const LIST_GAP := 0.0

var _shell: Control
var _top: Control
var _filters: Control
var _fade: TextureRect
var _list: InventoryList
var _book: Button
var _geo_key := ""
var _geo: CookV2.Geo


func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var backdrop := Control.new()
	backdrop.name = "BagFrame"
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	move_child(backdrop, 0)
	BagUi.frame(backdrop, "frame", Vector4(14, 150, 14, 77), "Frame")
	_shell = Control.new()
	_shell.name = "BagShell"
	_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shell.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_shell)
	move_child(_shell, 1)
	_top = Control.new()
	_top.name = "BagTop"
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_top)
	_filters = Control.new()
	_filters.name = "BagFilters"
	_filters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(_filters)
	_fade = _make_fade()
	_top.add_child(_fade)
	(%Holder.get_parent() as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_list = InventoryList.new()
	_list.filter_host = _filters
	%Holder.add_child(_list)
	resized.connect(_layout)
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			_layout()
			_update_book())
	Events.state_changed.connect(_update_book)
	_layout.call_deferred()


## A casca chama isto quando a linha 2 do HUD some; a Mochila tem geometria própria e ignora.
func set_content_top(_top_margin: float) -> void:
	pass


func _layout() -> void:
	if not is_inside_tree() or size.x <= 0.0:
		return
	var bar := get_tree().root.find_child("TabBarArt", true, false) as Control
	if bar != null and not bar.resized.is_connected(_layout):
		bar.resized.connect(_layout)
	if _geo_key != "" and not is_visible_in_tree():
		return  # escondida: refaz ao aparecer (a barra de abas descendo refazia a lista a cada quadro)
	# O tamanho do PAI: o do próprio nó cresce com o conteúdo e realimentaria as margens.
	var base := (get_parent() as Control).size if get_parent() is Control and (get_parent() as Control).size.x > 0.0 else size
	var g := CookV2.shell_geo(self, false, base)
	if g.key != _geo_key:
		_geo_key = g.key
		_geo = g
		for child: Node in _shell.get_children():
			_shell.remove_child(child)
			child.queue_free()
		CookV2.build_frame(_shell, g, "Mochila")
		if _book != null:
			_top.remove_child(_book)
			_book.queue_free()
		_book = CookV2.header_button(_top, "BagRecipeBook", "book", Vector2(26.0, g.fy + 46.0 * g.kf),
			PetNotebook.open.bind("recipes"))
		_filters.position = Vector2(g.ix0, g.cream_top + FILTER_TOP + 4.0)
		_filters.size = Vector2(g.iw, InventoryList.FILTER_H)
		_fade.position = Vector2(g.ix0, g.cream_bot - 6.0 - 14.0)
		_fade.size = Vector2(g.iw, 14.0)
		_update_book()
		if _list.is_inside_tree():
			_list.refresh_layout()
	var margins := {
		"margin_left": roundi(g.ix0),
		"margin_right": roundi(base.x - g.ix1),
		"margin_top": roundi(_filters.position.y + InventoryList.FILTER_H + LIST_GAP),
		"margin_bottom": roundi(base.y - (g.cream_bot - 6.0)),
	}
	for key: String in margins:
		if $Margin.get_theme_constant(key) != int(margins[key]):
			$Margin.add_theme_constant_override(key, int(margins[key]))


func _update_book() -> void:
	if _book != null:
		_book.visible = GameState.has_upgrade("stove") and GameState.recipe_book_open()


func _make_fade() -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(CookV2.CREAM_BG, 0.0))
	gradient.set_color(1, CookV2.CREAM_BG)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(0, 1)
	texture.width = 8
	texture.height = 14
	var fade := TextureRect.new()
	fade.name = "ListFade"
	fade.texture = texture
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return fade
