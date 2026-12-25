class_name CookV2
extends RefCounted
## Peças e geometria da cozinha nova (fogão v2). Porta de `tools/art/cozinha_v2/montagem.py`: tudo é posto pela BORDA
## DESENHADA da peça (caixa onde o alfa passa de 200), nunca pela caixa da imagem, que tem sombra/brilho/folga diferentes
## em cada PNG. Unidade = pixel lógico da tela (1 unidade do Godot nas larguras-base 360/390/412).
##
## `box` e `contained` são as ÚNICAS maneiras de pôr uma peça `cv_*.png` na tela: elas descontam a folga de cada imagem
## e desenham a sombra/brilho para fora do retângulo pedido. `Geo` calcula todas as linhas a partir do miolo creme
## MEDIDO da moldura (`geo`); o teste `cook_v2_test` confere `CORE` contra o PNG de verdade.

const DIR := "res://assets/sprites/ui/cook_v2/"

## `[largura, altura, x0, y0, x1, y1]` por peça: tamanho do PNG e a caixa do alfa > 200 (x1/y1 exclusivos).
const CORE := {
	"alert": [142, 143, 2, 1, 141, 142],
	"bar_fill": [607, 106, 1, 2, 606, 105],
	"bar_trough": [965, 125, 1, 2, 964, 124],
	"book": [149, 149, 2, 3, 147, 147],
	"chef_badge": [215, 210, 2, 1, 213, 209],
	"page": [229, 264, 1, 1, 228, 263],
	"page_empty": [228, 266, 2, 1, 227, 265],
	"arrow": [167, 168, 1, 1, 166, 167],
	"button_green": [461, 114, 1, 1, 459, 112],
	"button_locked": [300, 145, 1, 3, 299, 143],
	"button_yellow": [445, 115, 0, 2, 444, 113],
	"card": [220, 276, 4, 1, 219, 274],
	"card_on": [224, 290, 7, 7, 219, 282],
	"card_out": [281, 278, 2, 2, 280, 277],
	"check": [141, 143, 1, 2, 140, 142],
	"close": [149, 149, 2, 3, 147, 147],
	"filter": [603, 99, 1, 2, 601, 98],
	"filter_on": [314, 99, 1, 2, 313, 98],
	"frame": [618, 1401, 0, 4, 618, 1400],
	"frame_slim": [618, 1401, 0, 14, 618, 1400],
	"ingredient": [169, 168, 1, 3, 168, 167],
	"mystery_bowl": [267, 252, 1, 1, 266, 251],
	"pill_gold": [163, 81, 1, 2, 163, 79],
	"pill_missing": [210, 77, 2, 1, 209, 76],
	"pill_neutral": [157, 81, 1, 2, 156, 79],
	"pill_ok": [210, 79, 1, 1, 209, 78],
	"plank": [405, 153, 7, 2, 404, 149],
	"ready_pill": [193, 69, 1, 1, 192, 68],
	"ribbon_new": [326, 129, 1, 1, 326, 128],
	"scroll_down": [82, 58, 1, 2, 81, 56],
	"scroll_thumb": [55, 158, 2, 2, 53, 157],
	"scroll_track": [62, 407, 2, 1, 61, 406],
	"scroll_up": [83, 57, 2, 1, 82, 56],
	"shelf": [408, 140, 3, 2, 405, 136],
	"slot": [202, 197, 2, 2, 200, 195],
	"slot_free": [196, 193, 2, 1, 194, 192],
	"slot_locked": [202, 193, 2, 1, 201, 191],
	"tab": [201, 201, 2, 2, 200, 200],
	"tab_on": [210, 211, 4, 5, 204, 204],
	"tag_dairy": [165, 80, 5, 1, 164, 79],
	"tag_free": [163, 81, 1, 1, 161, 79],
	"tag_fruit": [158, 81, 1, 1, 157, 79],
	"tag_grain": [158, 81, 1, 1, 157, 79],
	"tag_legume": [160, 81, 1, 1, 159, 79],
	"tag_protein": [163, 81, 1, 1, 158, 79],
	"tray": [980, 191, 1, 1, 978, 190],
}

# --- Moldura (pixels da fonte `cv_frame.png`, espelhada em torno de x = 309) ---
const F_WOOD_L := 14
const F_WOOD_R := 603
const F_CREAM_L := 36
const F_CREAM_R := 581
const F_PLAQUE_BOT := 86
const F_CREAM_BOT := 1355
const F_TOP_BAND := 150
const F_BOT_BAND := 110
const F_AXIS := 309
## Prateleira da fila: bandeja creme nas linhas 6..87 e tábua da frente 88..136 da fonte.
const SHELF_TRAY_TOP := 6
const SHELF_TRAY_BOT := 87
const SHELF_LIP_BOT := 136
const SHELF_K := 0.42
## Casca enxuta (fogão e Livro de receitas, `compact_shell_geo`): moldura `cv_frame_slim` sem placa (folhas em y 2, viga nas
## linhas 36..66 da fonte, creme logo depois) e o cabeçalho numa linha só montado sobre a viga.
const SLIM_CREAM_TOP := 66
const COMPACT_TOP := 2.0  # as folhas começam aqui
const COMPACT_HEADER_Y := 24.0  # meio da linha do cabeçalho
const COMPACT_DISC := 38.0  # bolinhas do livro e do X no cabeçalho
const PAW_GREEN := Palette.GO
const TAB_SIDE := 7.0  # folga entre a borda do miolo creme e as linhas de conteúdo

# --- Cores ---
const INK := Palette.WOOD_INK
const INK_SOFT := Color8(150, 112, 76)
const LINE := Color8(214, 190, 152)
const WHITE := Color(1, 1, 1)
const GREEN_OUTLINE := Color8(30, 100, 40)
const RIBBON_OUTLINE := Color8(170, 60, 30)
const PLAQUE_TEXT := Color8(255, 246, 228)
const PLAQUE_OUTLINE := Color8(92, 48, 18)
const CREAM_BG := Color8(253, 245, 230)  # cor do miolo da moldura (para o esmaecer da lista)

const MIN_TAP := 44.0
const TYPES_IN := 2.0  # folga da fileira de tipos (casca enxuta) para dentro da coluna de conteúdo
const TYPES_GAP := 4.0  # vão mínimo entre as bolinhas de tipo
const BANNER_OVERLAP := 30.0  # a placa da moldura fica 30 px sobre o banner e o resto sobre a moldura
const TAB_LIFT := 9.0  # o miolo creme termina 9 px acima do topo da tábua de abas

static var _tex: Dictionary = {}
static var _crop: Dictionary = {}
static var _heart: Texture2D
static var _paw: Texture2D


static func tex(piece: String) -> Texture2D:
	if not _tex.has(piece):
		_tex[piece] = load(DIR + "cv_%s.png" % piece) as Texture2D
	return _tex[piece]


## Caixa da borda desenhada de uma peça como `Rect2` na imagem (x0, y0, largura e altura desenhadas).
static func core(piece: String) -> Rect2:
	var c: Array = CORE[piece]
	return Rect2(float(c[2]), float(c[3]), float(c[4] - c[2]), float(c[5] - c[3]))


## Desenha `piece` com a BORDA DESENHADA exatamente em `rect` (coordenadas do `parent`). `margins` = margem do nine-patch na fonte
## contada a partir da borda da imagem (inteiro ou [esq, cima, dir, baixo]; 0 = a imagem inteira esticada) e `k` = escala das
## bordas em unidades por pixel da fonte. A sombra/brilho que sobra fora da borda sai para fora do retângulo, na mesma escala.
static func box(parent: Node, piece: String, rect: Rect2, margins: Variant, k: float, node_name: String = "") -> Control:
	var c: Array = CORE[piece]
	var holder := Control.new()
	holder.name = node_name if node_name != "" else "Art_" + piece
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	holder.position = rect.position - Vector2(float(c[2]), float(c[3])) * k
	holder.size = rect.size + Vector2(float(c[2] + c[0] - c[4]), float(c[3] + c[1] - c[5])) * k
	var m: Array = []
	if margins is Array:
		m = margins
	else:
		var single := int(margins)
		m = [single, single, single, single]
	var texture := tex(piece)
	if int(m[0]) == 0 and int(m[1]) == 0 and int(m[2]) == 0 and int(m[3]) == 0:
		var rect_node := TextureRect.new()
		rect_node.texture = texture
		rect_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect_node.stretch_mode = TextureRect.STRETCH_SCALE
		rect_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect_node.size = holder.size
		holder.add_child(rect_node)
		holder.set_meta("art", rect_node)
	else:
		var nine := NinePatchRect.new()
		nine.texture = texture
		nine.patch_margin_left = int(m[0])
		nine.patch_margin_top = int(m[1])
		nine.patch_margin_right = int(m[2])
		nine.patch_margin_bottom = int(m[3])
		nine.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
		nine.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
		nine.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nine.scale = Vector2(k, k)
		nine.size = holder.size / k
		holder.add_child(nine)
		holder.set_meta("art", nine)
	holder.set_meta("piece", piece)
	holder.set_meta("k", k)
	holder.set_meta("nine", not (int(m[0]) == 0 and int(m[1]) == 0 and int(m[2]) == 0 and int(m[3]) == 0))
	parent.add_child(holder)
	return holder


## Peça quase quadrada (bolinha, selo): a borda desenhada tem lado `size` e fica centrada em `center`.
static func contained(parent: Node, piece: String, center: Vector2, size: float, node_name: String = "") -> Control:
	var drawn := core(piece)
	var k := size / drawn.size.x
	var h := drawn.size.y * k
	return box(parent, piece, Rect2(center.x - size / 2.0, center.y - h / 2.0, size, h), 0, k, node_name)


## Espaço (fila, panela): a borda desenhada cabe num quadrado `size`×`size` com a escala da largura, como no `slot_box` do script.
static func square(parent: Node, piece: String, pos: Vector2, size: float, node_name: String = "") -> Control:
	var drawn := core(piece)
	return box(parent, piece, Rect2(pos, Vector2(size, size)), 0, size / drawn.size.x, node_name)


## Move/redimensiona uma peça criada por `box` para que a borda desenhada caia em `rect` (mesma peça e mesma escala `k`).
static func place(holder: Control, rect: Rect2) -> void:
	var c: Array = CORE[str(holder.get_meta("piece"))]
	var k := float(holder.get_meta("k"))
	holder.position = rect.position - Vector2(float(c[2]), float(c[3])) * k
	holder.size = rect.size + Vector2(float(c[2] + c[0] - c[4]), float(c[3] + c[1] - c[5])) * k
	var art := holder.get_meta("art") as Control
	if bool(holder.get_meta("nine")):
		art.size = holder.size / k
	else:
		art.size = holder.size


## Troca a imagem de uma peça já criada por `box`/`contained` (mesma geometria, outra peça com as mesmas margens).
static func swap(holder: Control, piece: String) -> void:
	var art := holder.get_meta("art") as Control
	if art is NinePatchRect:
		(art as NinePatchRect).texture = tex(piece)
	else:
		(art as TextureRect).texture = tex(piece)


# --- Texto ---------------------------------------------------------------------------------

## Maior fonte entre `px` e `min_px` em que o texto cabe em `lines` linhas dentro de `rect`; senão o `min_px` (e o teste acusa).
static func fit_px(value: String, rect_size: Vector2, px: int, min_px: int, lines: int) -> int:
	var font := HomeUi.theme(px, INK).default_font
	for size in range(px, min_px - 1, -1):
		var measured := font.get_multiline_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, rect_size.x, size)
		var count := int(round(measured.y / maxf(1.0, font.get_height(size))))
		# Com várias linhas o rótulo quebra assim que passa da largura (sem a folga de 0,5 px): a medida não pode ser mais generosa.
		if measured.y <= rect_size.y + 0.5 and count <= lines and measured.x <= rect_size.x + (0.5 if lines <= 1 else 0.0):
			return size
	return min_px


## Rótulo da fonte da madeira dentro de `rect` (encolhe até caber; `lines` > 1 quebra a linha).
static func txt(parent: Node, value: String, rect: Rect2, px: int, color: Color = INK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, min_px: int = 9, lines: int = 1, outline_color: Color = Color(0, 0, 0, 0), outline_size: int = 0, node_name: String = "") -> Label:
	var result := Label.new()
	# O tema (fonte) vem ANTES do texto e do tamanho: senão o tamanho mínimo da fonte padrão (16 px) engorda a caixa.
	var chosen := fit_px(value, rect.size, px, min_px, lines)
	var look := HomeUi.theme(chosen, color, outline_color, outline_size)
	result.theme = look
	# Overrides vencem o tema da casca (que define fonte/tamanho de Label e engordaria o tamanho mínimo).
	result.add_theme_font_override("font", look.default_font)
	result.add_theme_font_size_override("font_size", chosen)
	result.add_theme_color_override("font_color", color)
	if outline_size > 0:
		result.add_theme_color_override("font_outline_color", outline_color)
		result.add_theme_constant_override("outline_size", outline_size)
	else:
		result.add_theme_constant_override("outline_size", 0)
	result.text = value
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.horizontal_alignment = align
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result.add_theme_constant_override("line_spacing", 0)
	result.add_theme_stylebox_override("normal", StyleBoxEmpty.new())  # o tema da casca pode dar margens ao Label
	if lines > 1:
		result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		result.max_lines_visible = lines
	result.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	if node_name != "":
		result.name = node_name
	parent.add_child(result)
	# Só depois de entrar na árvore (com a fonte já resolvida) o tamanho não é engordado pelo mínimo da fonte padrão de 16 px.
	result.position = rect.position
	result.size = rect.size
	if not result.is_inside_tree():
		# Montado fora da árvore: o tamanho mínimo ainda usa a fonte padrão e engorda a caixa; reaplica ao entrar.
		result.tree_entered.connect(func() -> void:
			result.set_deferred("size", rect.size), CONNECT_ONE_SHOT)
	return result


## Texto de uma linha com o meio em (x, y): `anchor` "c" centraliza em x, "l" começa em x, "r" termina em x.
static func at(parent: Node, value: String, x: float, y: float, px: int, color: Color = INK, anchor: String = "c", min_px: int = 9, max_width: float = 0.0, outline_color: Color = Color(0, 0, 0, 0), outline_size: int = 0, node_name: String = "") -> Label:
	var width := max_width if max_width > 0.0 else CookPanel.text_width(value, px) + 8.0
	var left := x - width / 2.0
	var align := HORIZONTAL_ALIGNMENT_CENTER
	if anchor == "l":
		left = x
		align = HORIZONTAL_ALIGNMENT_LEFT
	elif anchor == "r":
		left = x - width
		align = HORIZONTAL_ALIGNMENT_RIGHT
	var height := ceilf(px * 1.5)
	return txt(parent, value, Rect2(left, y - height / 2.0, width, height), px, color, align, min_px, 1, outline_color, outline_size, node_name)


# --- Imagens de itens ------------------------------------------------------------------------

## Recorta uma textura na caixa opaca (alfa > 0) para o desenho caber no quadrado sem a folga transparente.
static func cropped(texture: Texture2D, key: String) -> Texture2D:
	if texture.has_meta("tight"):
		return texture  # prato montado: já vem recortado (e fica só no cache do `DishArt`)
	if _crop.has(key):
		return _crop[key]
	var image := texture.get_image()
	var used := image.get_used_rect()
	var result: Texture2D = texture
	if used.size.x > 0 and used.size != image.get_size():
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(used)
		result = atlas
	_crop[key] = result
	return result


## Comida ilustrada (recortada e ajustada a `size`) ou, sem ela, o ícone pixel em escala inteira e nítido; centrada em `center`.
static func item(parent: Node, item_id: String, center: Vector2, size: float, node_name: String = "") -> TextureRect:
	var result := TextureRect.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var food := StationWood.food_texture(item_id)
	if food != null:
		result.texture = cropped(food, "food:" + item_id)
		result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		result.size = Vector2(size, size)
	else:
		var icon := Database.item_icon(item_id)
		result.texture = icon
		result.stretch_mode = TextureRect.STRETCH_SCALE
		result.texture_filter = UiKit.filter_for(result.texture)
		var native := Vector2(1, 1)
		if icon != null:
			native = icon.get_size()
		var factor := 1.0
		if native.x <= 32.0:
			factor = maxf(1.0, roundf(size / native.x))  # pixel art: escala inteira e nítida
		else:
			factor = size / maxf(native.x, native.y)  # ilustração maior: reduz suave
			result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		result.size = native * factor
	result.position = center - result.size / 2.0
	if node_name != "":
		result.name = node_name
	parent.add_child(result)
	return result


## Imagem suave encaixada em `size` (sem esticar), centrada em `center`.
static func picture(parent: Node, texture: Texture2D, center: Vector2, size: Vector2, node_name: String = "", faded: float = 1.0) -> TextureRect:
	var result := TextureRect.new()
	result.texture = texture
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.size = size
	result.position = center - size / 2.0
	result.modulate.a = faded
	if node_name != "":
		result.name = node_name
	parent.add_child(result)
	return result


## Textura de PNG da interface (pasta `home`, `recipe_book`, `icons`...), com cache.
static func file_texture(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Coração do botão "Cozinhar junto": a arte do cuidado sem o risco do canto de baixo e recortada na caixa opaca.
static func heart_texture() -> Texture2D:
	if _heart != null:
		return _heart
	var source := load(HomeUi.DIR + "home_care_heart.png") as Texture2D
	var image := source.get_image()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	for y in range(176, image.get_height()):
		for x in range(150, image.get_width()):
			image.set_pixel(x, y, Color(0, 0, 0, 0))
	var used := image.get_used_rect()
	_heart = ImageTexture.create_from_image(image.get_region(used))
	return _heart


static func hat_texture() -> Texture2D:
	return file_texture("res://assets/sprites/ui/recipe_book/rb_chef_hat.png")


static func bowl_texture(type_id: String) -> Texture2D:
	return file_texture("res://assets/sprites/ui/recipe_book/rb_bowl_%s.png" % type_id)


## Estrelas do prato com `height` de altura (largura proporcional).
static func stars(parent: Node, count: int, pos: Vector2, height: float, node_name: String = "DishStars") -> TextureRect:
	var texture := CookPanel.stars_texture(count, false)
	var result := TextureRect.new()
	result.name = node_name
	result.texture = texture
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_SCALE
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.size = Vector2(height * texture.get_width() / texture.get_height(), height)
	result.position = pos
	result.set_meta("count", count)
	parent.add_child(result)
	return result


## Relógio pequeno (`ck_clock`) com `height` de altura.
static func clock(parent: Node, pos: Vector2, height: float) -> TextureRect:
	var texture := CookPanel.tex("clock")
	var result := TextureRect.new()
	result.name = "Clock"
	result.texture = texture
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_SCALE
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.size = Vector2(height * texture.get_width() / texture.get_height(), height)
	result.position = pos
	parent.add_child(result)
	return result


## Área de toque de pelo menos 44 px ao redor de um Control (o desenho não muda): filho `Hit`.
static func tap_target(control: Control, action: Callable) -> Control:
	var grow := Vector4(maxf(0.0, (MIN_TAP - control.size.x) / 2.0), maxf(0.0, (MIN_TAP - control.size.y) / 2.0), 0.0, 0.0)
	grow.z = grow.x
	grow.w = grow.y
	return CookPanel.widen(control, grow, action)


## Control sem desenho em `rect` com um `Hit` de 44 px no mínimo.
static func button(parent: Node, node_name: String, rect: Rect2, action: Callable) -> Control:
	var result := Control.new()
	result.name = node_name
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.position = rect.position
	result.size = rect.size
	parent.add_child(result)
	tap_target(result, action)
	return result


## Os dois botões grandes (sempre do mesmo tamanho, lado a lado, 8 px entre eles) em `x0..x1` com o topo em `y`.
## Cada descrição: `{name, text, action, locked, icon}` (`icon` = "hat" ou "heart" ou ""). Trancado = peça apagada (não é `disabled`:
## o toque chama a ação, que diz o motivo). Devolve [esquerdo, direito].
static func two_buttons(parent: Node, x0: float, x1: float, y: float, left: Dictionary, right: Dictionary, height: float = Geo.BTN_H) -> Array[Control]:
	var width := (x1 - x0 - 8.0) / 2.0
	var result: Array[Control] = []
	for side in 2:
		var data: Dictionary = left if side == 0 else right
		var locked := bool(data.get("locked", false))
		var node := Control.new()
		node.name = str(data.name)
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.position = Vector2(x0 + side * (width + 8.0), y)
		node.size = Vector2(width, height)
		node.set_meta("locked", locked)
		parent.add_child(node)
		var rect := Rect2(Vector2.ZERO, node.size)
		if locked:
			box(node, "button_locked", rect, 70, height / 141.0, "Art")
		elif side == 0:
			box(node, "button_green", rect, 57, height / 111.0, "Art")
		else:
			box(node, "button_yellow", rect, 57, height / 111.0, "Art")
		var icon_left := 22.0 if side == 0 else 20.0
		var icon_width := 24.0 if side == 0 else 20.0
		var texture: Texture2D = null
		match str(data.get("icon", "")):
			"hat":
				texture = hat_texture()
			"heart":
				texture = heart_texture()
		var text_left := 12.0
		if texture != null:
			var icon_size := Vector2(icon_width, icon_width * texture.get_height() / texture.get_width())
			picture(node, texture, Vector2(icon_left, height / 2.0), icon_size, "Icon")
			text_left = 34.0 if side == 0 else 32.0
		var color := INK if locked else (WHITE if side == 0 else INK)
		var outline := GREEN_OUTLINE if side == 0 and not locked else Color(0, 0, 0, 0)
		# Sem ícone o texto fica no meio do botão (mesma folga dos dois lados).
		var text_right := 12.0 if texture == null else 0.0
		txt(node, str(data.text), Rect2(text_left, 0, width - text_left - text_right, height), 13, color, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, outline, 2 if outline.a > 0.0 else 0, "Text")
		tap_target(node, data.action as Callable)
		result.append(node)
	return result


## Bolinha de tipo de prato (48 px + nome embaixo): a mesma peça nas duas abas. `bowl` = tigela do livro de receitas (ou `item_id`
## = ícone pixel quando o tipo não tem tigela). Trancada = bolinha apagada com cadeado. Escolhida/não só troca a peça do fundo.
## O nome da bolinha tem mais de uma palavra e não cabe em uma linha (vai para duas).
static func tab_label_wraps(label: String, label_width: float, name_px: int = 11) -> bool:
	return label.contains(" ") and CookPanel.text_width(label, name_px) > label_width - 10.0


static func tab_card(node_name: String, label: String, bowl: Texture2D, item_id: String, locked: bool, on: bool, label_width: float, name_px: int = 11, disc: float = Geo.DISC, min_px: int = 0) -> Control:
	var card := Control.new()
	card.name = node_name
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size = Vector2(disc, disc + 20.0)
	var center := Vector2(disc / 2.0, disc / 2.0)
	var scale := disc / Geo.DISC  # a tigela e o cadeado acompanham a bolinha
	card.set_meta("disc", disc)
	if disc < MIN_TAP:
		card.set_meta("hit_pad", Vector2((MIN_TAP - disc) / 2.0, 0.0))  # o toque continua com 44 px
	set_tab_art(card, on)
	if bowl != null:
		picture(card, bowl, center + Vector2(0, 1), Vector2(34, 34.0 * bowl.get_height() / bowl.get_width()) * scale, "Bowl", 0.4 if locked else 1.0)
	elif item_id != "":
		var icon := item(card, item_id, center + Vector2(0, 1), 34.0 * scale, "Bowl")
		icon.modulate.a = 0.4 if locked else 1.0
	if locked:
		var lock := file_texture(HomeUi.DIR + "farm_lock.png")
		picture(card, lock, center + Vector2(0, 2), Vector2(20, 20.0 * lock.get_height() / lock.get_width()) * scale, "LockIcon")
	if tab_label_wraps(label, label_width, name_px):
		# Nome com espaço que não cabe numa linha ("Para vender"): duas linhas de 12 px, sem encolher nem cortar.
		card.size.y = disc + 30.0
		txt(card, label, Rect2(disc / 2.0 - label_width / 2.0, disc + 1.0, label_width, 28), 12, INK_SOFT if locked else INK, HORIZONTAL_ALIGNMENT_CENTER, 12, 2, Color(0, 0, 0, 0), 0, "Name")
	else:
		txt(card, label, Rect2(disc / 2.0 - label_width / 2.0, disc + (1.0 if name_px <= 12 else 0.0), label_width, 16.0 if name_px <= 12 else 19.0), name_px, INK_SOFT if locked else INK, HORIZONTAL_ALIGNMENT_CENTER, min_px if min_px > 0 else (9 if name_px <= 11 and disc >= Geo.DISC else name_px), 1, Color(0, 0, 0, 0), 0, "Name")
	card.set_meta("selected", on)
	card.set_meta("locked", locked)
	return card


## Troca o fundo da bolinha (escolhida × normal) refazendo a peça pela borda desenhada.
static func set_tab_art(card: Control, on: bool) -> void:
	var old := card.get_node_or_null("Art")
	if old != null:
		card.remove_child(old)
		old.queue_free()
	var disc := float(card.get_meta("disc", Geo.DISC))
	var art := contained(card, "tab_on" if on else "tab", Vector2(disc / 2.0, disc / 2.0), disc, "Art")
	card.move_child(art, 0)
	card.set_meta("selected", on)


# --- Casca comum (fogão e Livro de receitas) -----------------------------------------------------

## Geometria da tela para o `host` (a tela inteira): placa logo abaixo da linha 1 do HUD e miolo creme terminando `TAB_LIFT`
## acima da tábua de abas (`TabBarArt`).
## `reference`: tamanho a usar no lugar do `host.size` (telas que crescem com o conteúdo passam o tamanho do PAI,
## senão a margem calculada a partir do próprio tamanho realimenta o crescimento em tela baixa e larga).
static func shell_geo(host: Control, banner: bool = false, reference: Vector2 = Vector2.ZERO) -> Geo:
	var host_size := reference if reference != Vector2.ZERO else host.size
	var origin := host.get_global_rect().position
	var tab_art := host.get_tree().root.find_child("TabBarArt", true, false) as Control
	# O lugar de repouso da tábua: ela desce com a roda de comidas e com a caixa de sementes.
	var art_top := (tab_art.get_global_rect().position.y - tab_art.offset_bottom - origin.y) if tab_art != null else host_size.y - 104.0
	var plaque_top := Hud.ROW2_TOP - 3.0 - origin.y
	if banner:
		plaque_top = banner_height(host_size.y) - BANNER_OVERLAP - origin.y
	return geo(host_size.x, plaque_top, art_top - TAB_LIFT)


## Altura do banner de cena (de y = 0, atrás do HUD, até a junção com a moldura): a linha 1 do HUD mais o trecho de cena visível
## abaixo dela (112 px em 360×780, cresce um pouco em telas mais altas).
static func banner_height(screen_h: float) -> float:
	return Hud.ROW2_TOP + clampf(104.0 + (screen_h - 780.0) * 0.3, 104.0, 150.0)


## Moldura de madeira com folhas e placa de título (nós `Backdrop`, `Frame`, `Title`). O fundo engole o toque: nada chega ao mapa.
static func build_frame(layer: Control, g: Geo, title: String) -> void:
	var top := g.fy + 4.0 * g.kf
	var backdrop := Control.new()
	backdrop.name = "Backdrop"
	backdrop.position = Vector2(4, top)
	backdrop.size = Vector2(g.w - 8.0, g.frame_bottom - top)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(backdrop)
	var frame_w := float(CORE["frame"][0]) * g.kf
	box(layer, "frame", Rect2(g.fx, top, frame_w, g.frame_bottom - g.fy - 5.0 * g.kf),
		[0, F_TOP_BAND, 0, F_BOT_BAND], g.kf, "Frame")
	# O título encolhe até caber dentro da placa (130 px na largura de 360).
	at(layer, title, g.w / 2.0, g.fy + 45.0 * g.kf, 21, PLAQUE_TEXT, "c", 9, 130.0, PLAQUE_OUTLINE, 3, "Title")


## X de madeira (36 px desenhados, toque de 44) no canto de cima à direita, inteiro dentro da tela.
static func build_close(layer: Control, g: Geo, action: Callable) -> Control:
	var button := BagUi.plain_button(action)
	button.name = "CloseButton"
	button.custom_minimum_size = Vector2(MIN_TAP, MIN_TAP)
	button.size = Vector2(MIN_TAP, MIN_TAP)
	button.position = Vector2(g.w - 6.0 - 18.0, g.fy + 64.0 * g.kf) - Vector2(MIN_TAP, MIN_TAP) / 2.0
	contained(button, "close", Vector2(MIN_TAP, MIN_TAP) / 2.0, 36.0, "Art")
	layer.add_child(button)
	return button


## Casca enxuta do fogão e do Livro de receitas: o painel cobre o HUD (que some enquanto ele está aberto), moldura sem placa
## e cabeçalho numa linha só. O fundo segue igual ao da casca comum (`TAB_LIFT` acima da tábua de abas).
static func compact_shell_geo(host: Control) -> Geo:
	var origin := host.get_global_rect().position
	var tab_art := host.get_tree().root.find_child("TabBarArt", true, false) as Control
	var art_top := (tab_art.get_global_rect().position.y - origin.y) if tab_art != null else host.size.y - 104.0
	return compact_geo(host.size.x, COMPACT_TOP - origin.y, art_top - TAB_LIFT)


## Onde começa o escurecido das janelinhas/painéis de baixo: no alto da moldura visível.
static func dim_top(g: Geo) -> float:
	return g.fy + (float(CORE["frame_slim"][3]) * g.kf if g.compact else 0.0)


## Moldura enxuta (nós `Backdrop`, `Frame`): as folhas começam no topo; não há placa nem título.
static func build_compact_frame(layer: Control, g: Geo) -> void:
	var slim_top := float(CORE["frame_slim"][3])
	var top := g.fy + slim_top * g.kf
	var backdrop := Control.new()
	backdrop.name = "Backdrop"
	backdrop.position = Vector2(4, top)
	backdrop.size = Vector2(g.w - 8.0, g.frame_bottom - top)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(backdrop)
	box(layer, "frame_slim", Rect2(g.fx, top, float(CORE["frame_slim"][0]) * g.kf, g.frame_bottom - g.fy - (slim_top + 1.0) * g.kf),
		[0, F_TOP_BAND, 0, F_BOT_BAND], g.kf, "Frame")


## Botão redondo de madeira do cabeçalho enxuto (`piece` = "close" ou "book"), 38 px desenhados e toque de 48, centrado em `center`.
static func header_button(layer: Control, node_name: String, piece: String, center: Vector2, action: Callable) -> Control:
	var button := BagUi.plain_button(action)
	button.name = node_name
	button.custom_minimum_size = Vector2(48, 48)
	button.size = Vector2(48, 48)
	button.position = center - button.size / 2.0
	contained(button, piece, button.size / 2.0, COMPACT_DISC, "Art")
	layer.add_child(button)
	return button


## X do cabeçalho enxuto (mesmo nome `CloseButton` do X comum).
static func build_compact_close(layer: Control, g: Geo, action: Callable) -> Control:
	return header_button(layer, "CloseButton", "close", Vector2(g.w - 36.0, g.header_y), action)


## Patinha creme (a pata do faro recolorida: o `modulate` sozinho não clareia o marrom).
static func paw_texture() -> Texture2D:
	if _paw != null:
		return _paw
	var image := (load("res://assets/sprites/ui/icons/find_paw.png") as Texture2D).get_image()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	var cream: Color = Palette.WOOD_CREAM
	for y in image.get_height():
		for x in image.get_width():
			image.set_pixel(x, y, Color(cream, image.get_pixel(x, y).a))
	var region := image.get_region(image.get_used_rect())
	region.generate_mipmaps()
	_paw = ImageTexture.create_from_image(region)
	return _paw


## Selo "Para crescer" enxuto: bolinha verde com a patinha, centrada em `center`.
static func paw_badge(parent: Node, center: Vector2, size: float, node_name: String = "GrowBadge") -> Control:
	var badge := Panel.new()
	badge.name = node_name
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = PAW_GREEN
	style.set_corner_radius_all(int(ceilf(size / 2.0)))
	style.border_color = Palette.WOOD_CREAM
	style.set_border_width_all(1)
	style.anti_aliasing = true
	badge.add_theme_stylebox_override("panel", style)
	badge.custom_minimum_size = Vector2(size, size)
	badge.size = Vector2(size, size)
	badge.position = center - badge.size / 2.0
	parent.add_child(badge)
	var paw := paw_texture()
	var paw_w := size * 0.68
	picture(badge, paw, badge.size / 2.0, Vector2(paw_w, paw_w * paw.get_height() / paw.get_width()), "Paw")
	return badge


## Pega o toque fora do painel (tela cheia, z 4 absoluto): soltar o dedo chama `action` e o toque nunca chega ao mapa.
static func make_catcher(host: Control, node_name: String, action: Callable) -> Control:
	var catcher := Control.new()
	catcher.name = node_name
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.z_index = 4
	catcher.z_as_relative = false
	catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	catcher.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
			action.call()
		catcher.accept_event())
	host.add_child(catcher)
	return catcher


## Barra de progresso ilustrada (`cv_bar_trough` + `cv_bar_fill`) em `rect`: o preenchimento mel vale `fraction` do vão do trilho.
static func progress_bar(parent: Node, rect: Rect2, fraction: float, node_name: String = "Bar") -> Control:
	var bar := Control.new()
	bar.name = node_name
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.position = rect.position
	bar.size = rect.size
	bar.set_meta("fraction", clampf(fraction, 0.0, 1.0))
	parent.add_child(bar)
	var k_track := rect.size.y / float(core("bar_trough").size.y)
	box(bar, "bar_trough", Rect2(Vector2.ZERO, rect.size), [60, 0, 60, 0], k_track, "Track")
	var inset := maxf(1.5, rect.size.y * 0.2)
	var height := rect.size.y - inset * 2.0
	var k_fill := height / float(core("bar_fill").size.y)
	var min_w := 2.0 * 50.0 * k_fill
	var width := (rect.size.x - inset * 2.0) * clampf(fraction, 0.0, 1.0)
	if width >= min_w * 0.8:
		box(bar, "bar_fill", Rect2(inset, inset, maxf(width, min_w), height), [50, 0, 50, 0], k_fill, "Fill")
	return bar


## Botãozinho amarelo (`cv_button_yellow`) `rect` com texto; o toque tem no mínimo 44 px. `locked` = peça apagada (o toque chama a ação).
## `in_scroll` = filho direto do `content` de um `CookScroll`: o toque é a meta `on_tap` (com folga `hit_pad`), sem `Hit` que engoliria o arrasto.
static func small_button(parent: Node, node_name: String, caption: String, rect: Rect2, action: Callable, locked: bool = false, in_scroll: bool = false) -> Control:
	var node := Control.new()
	node.name = node_name
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.position = rect.position
	node.size = rect.size
	node.set_meta("locked", locked)
	parent.add_child(node)
	if locked:
		box(node, "button_locked", Rect2(Vector2.ZERO, rect.size), 70, rect.size.y / 141.0, "Art")
	else:
		box(node, "button_yellow", Rect2(Vector2.ZERO, rect.size), 57, rect.size.y / 111.0, "Art")
	txt(node, caption, Rect2(4, 0, rect.size.x - 8.0, rect.size.y), 12, INK_SOFT if locked else INK, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, Color(0, 0, 0, 0), 0, "Text")
	if in_scroll:
		node.set_meta("on_tap", action)
		node.set_meta("hit_pad", Vector2(maxf(0.0, (MIN_TAP - rect.size.x) / 2.0), maxf(0.0, (MIN_TAP - rect.size.y) / 2.0)))
	else:
		tap_target(node, action)
	return node


## Quantas linhas `value` ocupa em `width` com a fonte da madeira em `px` (para dimensionar caixas antes de desenhá-las).
static func line_count(value: String, width: float, px: int) -> int:
	var font := HomeUi.theme(px, INK).default_font
	var measured := font.get_multiline_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, width, px)
	return maxi(1, int(round(measured.y / maxf(1.0, font.get_height(px)))))


# --- Geometria -------------------------------------------------------------------------------

## Todas as linhas da tela (mesma conta do `montagem.py`), em unidades da tela.
class Geo extends RefCounted:
	var w := 0.0
	var kf := 1.0
	var fx := 0.0
	var fy := 0.0
	var frame_bottom := 0.0
	var cream_l := 0.0
	var cream_r := 0.0
	var cream_top := 0.0
	var cream_bot := 0.0
	var mid := 0.0
	var ix0 := 0.0
	var ix1 := 0.0
	var iw := 0.0
	var toggle := Rect2()
	var label_y := 0.0
	var shelf := Rect2()
	var slot := 0.0
	var slot_y := 0.0
	var slot_xs: Array[float] = []
	var tabs_y := 0.0
	var mid_top := 0.0
	var types_bot := 0.0
	var plank := Rect2()
	var px0 := 0.0
	var px1 := 0.0
	var py := 0.0
	var btn_y := 0.0
	var key := ""
	# Só a casca enxuta muda o que vem abaixo (as outras telas ficam com os valores de sempre).
	var compact := false
	var disc := DISC
	var arrow := ARROW
	var name_px := 11  # nome embaixo da bolinha de tipo
	var name_min := 11
	var btn_h := BTN_H
	var p_in := P_IN
	var header_y := 0.0
	var shelf_k := 0.42
	var list_top := 0.0

	const DISC := 48.0
	const ARROW := 30.0
	const PLANK_H := 122.0
	const PLANK_K := 0.40
	const P_IN := 13.0
	const BTN_H := 42.0
	const TOGGLE := Vector2(224, 32)


## Calcula a geometria para uma tela de largura `w`: placa da moldura em `plaque_top` e miolo creme terminando 3 acima de `tab_top`.
static func geo(w: float, plaque_top: float, tab_top: float) -> Geo:
	var g := Geo.new()
	g.w = w
	g.kf = (w - 8.0) / float(F_WOOD_R - F_WOOD_L + 1)
	g.fx = 4.0 - F_WOOD_L * g.kf
	g.fy = plaque_top - float(CORE["frame"][3]) * g.kf
	g.cream_bot = tab_top - 3.0
	g.frame_bottom = g.cream_bot + (float(CORE["frame"][1]) - F_CREAM_BOT) * g.kf
	g.cream_l = g.fx + F_CREAM_L * g.kf
	g.cream_r = g.fx + (F_CREAM_R + 1) * g.kf
	g.cream_top = g.fy + F_PLAQUE_BOT * g.kf
	g.mid = (g.cream_l + g.cream_r) / 2.0
	g.ix0 = g.cream_l + TAB_SIDE
	g.ix1 = g.cream_r - TAB_SIDE
	g.iw = g.ix1 - g.ix0
	var y := g.cream_top + 6.0
	g.toggle = Rect2(g.mid - Geo.TOGGLE.x / 2.0, y, Geo.TOGGLE.x, Geo.TOGGLE.y)
	y += Geo.TOGGLE.y + 7.0
	g.label_y = y + 6.0
	y += 15.0
	var shelf_w := g.iw + 6.0
	g.slot = roundf(maxf(56.0, minf(64.0, (shelf_w - 2.0 * (26.0 * SHELF_K + 6.0) - 3.0 * 12.0) / 4.0)))
	var tray_top := SHELF_TRAY_TOP * SHELF_K
	var lip := (SHELF_LIP_BOT - SHELF_TRAY_BOT) * SHELF_K
	var shelf_h := roundf(tray_top + 4.0 + g.slot - 3.0 + lip)
	g.shelf = Rect2(g.ix0 - 3.0, y, shelf_w, shelf_h)
	var inner_l := g.shelf.position.x + 26.0 * SHELF_K + 6.0
	var inner_r := g.shelf.position.x + shelf_w - 26.0 * SHELF_K - 6.0
	var gap := (inner_r - inner_l - 4.0 * g.slot) / 3.0
	g.slot_y = y + tray_top + 4.0
	for i in 4:
		g.slot_xs.append(inner_l + i * (g.slot + gap))
	y += shelf_h + 8.0
	g.tabs_y = y
	y += Geo.DISC + 20.0
	g.mid_top = y
	g.types_bot = y - 4.0
	g.plank = Rect2(g.ix0 - 3.0, g.cream_bot - 5.0 - Geo.PLANK_H, g.iw + 6.0, Geo.PLANK_H)
	g.px0 = g.plank.position.x + Geo.P_IN
	g.px1 = g.plank.position.x + g.plank.size.x - Geo.P_IN
	g.py = g.plank.position.y + Geo.P_IN
	g.btn_y = g.plank.position.y + Geo.PLANK_H - Geo.P_IN - Geo.BTN_H
	g.key = "%.2f|%.2f|%.2f" % [w, plaque_top, tab_top]
	return g


## Geometria enxuta para uma tela de largura `w`: folhas em `screen_top`, abas em `tab_top`. Blocos fixos ancorados no alto
## (cabeçalho, fila, bolinhas, filtro) e a tábua ancorada embaixo: a lista fica com toda a altura que sobrar.
static func compact_geo(w: float, screen_top: float, tab_top: float) -> Geo:
	var g := Geo.new()
	g.compact = true
	g.arrow = 30.0
	g.name_px = 13
	g.name_min = 12
	g.btn_h = 40.0
	g.p_in = 10.0
	g.shelf_k = 0.30
	g.w = w
	g.kf = (w - 8.0) / float(F_WOOD_R - F_WOOD_L + 1)
	g.fx = 4.0 - F_WOOD_L * g.kf
	g.fy = screen_top - float(CORE["frame_slim"][3]) * g.kf
	g.cream_bot = tab_top - 3.0
	g.frame_bottom = g.cream_bot + (float(CORE["frame_slim"][1]) - F_CREAM_BOT) * g.kf
	g.cream_l = g.fx + F_CREAM_L * g.kf
	g.cream_r = g.fx + (F_CREAM_R + 1) * g.kf
	g.cream_top = g.fy + SLIM_CREAM_TOP * g.kf
	g.mid = (g.cream_l + g.cream_r) / 2.0
	g.ix0 = g.cream_l + TAB_SIDE
	g.ix1 = g.cream_r - TAB_SIDE
	g.iw = g.ix1 - g.ix0
	# Cinco bolinhas inteiras + a seta dentro da coluna (com folga para a madeira): até 56 px, um pouco menos na tela mais estreita.
	g.disc = floorf(minf(56.0, (g.iw - 2.0 * TYPES_IN - g.arrow - 4.0 - 4.0 * TYPES_GAP) / 5.0))
	g.header_y = screen_top + COMPACT_HEADER_Y - COMPACT_TOP
	g.toggle = Rect2(g.mid - 105.0, g.header_y - 18.0, 210.0, 36.0)
	g.label_y = g.header_y
	g.slot = 46.0
	var tray_top := SHELF_TRAY_TOP * g.shelf_k
	var lip := (SHELF_LIP_BOT - SHELF_TRAY_BOT) * g.shelf_k
	var shelf_w := g.iw + 6.0
	g.shelf = Rect2(g.ix0 - 3.0, screen_top + 48.0, shelf_w, roundf(tray_top + 4.0 + g.slot - 3.0 + lip))
	var inner_l := g.shelf.position.x + 26.0 * g.shelf_k + 10.0
	var inner_r := g.shelf.end.x - 26.0 * g.shelf_k - 10.0
	var gap := (inner_r - inner_l - 4.0 * g.slot) / 3.0
	g.slot_y = g.shelf.position.y + tray_top + 4.0
	for i in 4:
		g.slot_xs.append(inner_l + i * (g.slot + gap))
	g.tabs_y = screen_top + 116.0
	g.mid_top = g.tabs_y + g.disc + 20.0
	g.types_bot = g.tabs_y + g.disc + 18.0
	g.list_top = g.mid_top + 34.0
	var plank_h := 110.0
	g.plank = Rect2(g.ix0 - 3.0, g.cream_bot - 4.0 - plank_h, g.iw + 6.0, plank_h)
	g.px0 = g.plank.position.x + g.p_in
	g.px1 = g.plank.end.x - g.p_in
	g.py = g.plank.position.y + g.p_in
	g.btn_y = g.plank.end.y - g.p_in - g.btn_h
	g.key = "c|%.2f|%.2f|%.2f" % [w, screen_top, tab_top]
	return g


## Quantas bolinhas INTEIRAS cabem na fileira de tipos (com a seta) e a distância entre elas, para `total` bolinhas.
## `x`/`pad`: onde a rolagem começa e a folga antes da 1ª bolinha; `arrow_x`: canto da seta; `label`: largura do nome.
## Na casca enxuta as bolinhas são grandes (cinco inteiras) e a fileira fica dentro da coluna, longe da madeira dos lados.
static func tab_layout(g: Geo, total: int, inset: float = 0.0) -> Dictionary:
	var left := g.ix0 + inset
	var right := g.ix1 - inset
	var x := left - 3.0
	var pad := 3.0
	var avail := right - left - g.arrow - 6.0
	var min_gap := 8.0
	if g.compact:
		left += TYPES_IN
		right -= TYPES_IN
		x = left - 4.0
		pad = 4.0
		avail = right - left - g.arrow - 4.0
		min_gap = TYPES_GAP
	var count := mini(total, int((avail - g.disc) / (g.disc + min_gap)) + 1)
	count = maxi(count, 1)
	var step := 0.0
	if count > 1:
		step = (avail - g.disc) / float(count - 1)
		if count == total:
			step = minf(step, 72.0 if g.compact else 68.0)  # poucas bolinhas não se espalham pela largura toda
	var label := minf(maxf(step, g.disc), 66.0) - 1.0 if g.compact else minf(maxf(step, g.disc), 64.0) - 2.0
	return {"avail": avail, "count": count, "step": step, "total": total, "x": x, "pad": pad, "arrow_x": right - g.arrow, "label": label}
