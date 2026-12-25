class_name LakePen
extends RefCounted
## Pincel da pesca: desenha num CanvasItem do jeito do canvas do laboratório (`tools/lab_briga`), para as telas de lá serem
## portadas quase linha a linha: pilha de transformações, `alpha` geral, peças por nome, discos, anéis e caminhos macios.
## Medidas em u (360 de largura). Use dentro do `_draw()` do item: `pen.begin(self)`.
## `alpha` vale para disc, ring, line, box, image, picture, text; `piece` e `glow` recebem a própria transparência (absoluta)
## e, como no laboratório, deixam `alpha` em 1 ao terminar.

const INK := Color("4a2408")
const CREAM := Color("fff3d6")
const SUN := Color("ffd93b")
const GOOD := Color("9dff86")
const BAD := Color("ffb6a6")
const SKY := Color("aee6ff")
const DEEP := Color("0b2c57")
const FONT := "res://assets/fonts/font_wood.tres"
const DISC_PX := 256
const HOOP_PX := 96
const HOOP_MAX := 9.0  ## anel inteiro até este raio (u) sai de uma imagem pronta: riscar bolha por bolha pesava
## [cor, onde o miolo cheio termina]
const GLOWS := {"white": [Color8(255, 250, 215), 0.25], "blue": [Color8(120, 215, 255), 0.45], "gold": [Color8(255, 210, 60), 0.45],
		"green": [Color8(150, 255, 110), 0.45], "red": [Color8(255, 70, 50), 0.45], "shade": [Color8(0, 12, 40), 0.55]}

static var _disc: Texture2D
static var _hoops: Dictionary = {}  ## espessura (décimos do raio) -> anel branco
static var _halos: Dictionary = {}  ## miolo -> textura branca
static var _font: Font
static var _boxes: Dictionary = {}
static var _nines: Dictionary = {}

var item: CanvasItem
var alpha := 1.0
var _at := Transform2D.IDENTITY
var _stack: Array = []


func begin(target: CanvasItem) -> void:
	item = target
	alpha = 1.0
	_at = Transform2D.IDENTITY
	_stack.clear()


# --- Transformações (as do canvas: valem para o que vem depois) -----------------------------------------------------

func save() -> void:
	_stack.push_back([_at, alpha])


func restore() -> void:
	var last: Array = _stack.pop_back()
	_at = last[0]
	alpha = last[1]
	item.draw_set_transform_matrix(_at)


func move(x: float, y: float) -> void:
	_at = _at.translated_local(Vector2(x, y))
	item.draw_set_transform_matrix(_at)


func turn(radians: float) -> void:
	_at = _at.rotated_local(radians)
	item.draw_set_transform_matrix(_at)


func grow(sx: float, sy: float) -> void:
	_at = _at.scaled_local(Vector2(sx, sy))
	item.draw_set_transform_matrix(_at)


## `ctx.transform(a, b, c, d, e, f)`.
func warp(a: float, b: float, c: float, d: float, e: float, f: float) -> void:
	_at = _at * Transform2D(Vector2(a, b), Vector2(c, d), Vector2(e, f))
	item.draw_set_transform_matrix(_at)


## Aumenta em volta de um ponto (o par translate/scale/translate do laboratório).
func grow_at(x: float, y: float, sx: float, sy: float) -> void:
	move(x, y)
	grow(sx, sy)
	move(-x, -y)


# --- Peças de arte --------------------------------------------------------------------------------------------------

func ready(id: String) -> bool:
	return LakeArt.tex(id) != null


## Peça centrada em (x, y) com a largura em u.
func piece(id: String, x: float, y: float, wide: float, a := 1.0, sx := 1.0, sy := 1.0, rot := 0.0, tint := Color.WHITE) -> void:
	alpha = 1.0
	if a <= 0.01:
		return
	var tex := LakeArt.tex(id)
	if tex == null:
		return
	var tall := wide * tex.get_height() / tex.get_width()
	var color := Color(tint.r, tint.g, tint.b, minf(1.0, a) * tint.a)
	if rot == 0.0 and sx == 1.0 and sy == 1.0:
		item.draw_texture_rect(tex, Rect2(x - wide * 0.5, y - tall * 0.5, wide, tall), false, color)
		return
	item.draw_set_transform_matrix(_at.translated_local(Vector2(x, y)).rotated_local(rot).scaled_local(Vector2(sx, sy)))
	item.draw_texture_rect(tex, Rect2(-wide * 0.5, -tall * 0.5, wide, tall), false, color)
	item.draw_set_transform_matrix(_at)


## Como `piece`, com uma textura de fora da lagoa (ícone de item, cadeado, selo). `wide` = largura em u.
func texture(tex: Texture2D, x: float, y: float, wide: float, a := 1.0, sx := 1.0, sy := 1.0, rot := 0.0, tint := Color.WHITE) -> void:
	alpha = 1.0
	if a <= 0.01 or tex == null:
		return
	var tall := wide * tex.get_height() / tex.get_width()
	item.draw_set_transform_matrix(_at.translated_local(Vector2(x, y)).rotated_local(rot).scaled_local(Vector2(sx, sy)))
	item.draw_texture_rect(tex, Rect2(-wide * 0.5, -tall * 0.5, wide, tall), false, Color(tint.r, tint.g, tint.b, minf(1.0, a) * tint.a))
	item.draw_set_transform_matrix(_at)


## `ctx.drawImage(img, x, y, w, h)`: canto de cima à esquerda, com o `alpha` geral.
func image(id: String, x: float, y: float, w: float, h: float, tint := Color.WHITE) -> void:
	var tex := LakeArt.tex(id)
	if tex != null and alpha > 0.004:
		item.draw_texture_rect(tex, Rect2(x, y, w, h), false, Color(tint.r, tint.g, tint.b, tint.a * minf(1.0, alpha)))


## A peça no tamanho natural (3 px = 1 u), com o ponto `anchor` (âncora de `lake_art.json`) em (0, 0) do que está valendo.
func stamp(id: String, anchor: Vector2, tint := Color.WHITE) -> void:
	var s := LakeArt.size(id)
	image(id, -anchor.x, -anchor.y, s.x, s.y, tint)


## Pedaço de uma textura (`from` em pixels dela) esticado em `to`.
func picture(id: String, from: Rect2, to: Rect2, tint := Color.WHITE) -> void:
	var tex := LakeArt.tex(id)
	if tex != null and alpha > 0.004:
		item.draw_texture_rect_region(tex, to, from, Color(tint.r, tint.g, tint.b, tint.a * minf(1.0, alpha)))


## Como `piece` (sem giro), mas cortada pelo retângulo `clip`. `flip` = virada para a esquerda.
func piece_in(clip: Rect2, id: String, x: float, y: float, wide: float, flip := false) -> void:
	var tex := LakeArt.tex(id)
	if tex == null:
		return
	var px := tex.get_width() / wide
	var whole := Rect2(x - wide * 0.5, y - tex.get_height() / px * 0.5, wide, tex.get_height() / px)
	var part := whole.intersection(clip)
	if part.size.x <= 0.2 or part.size.y <= 0.2:
		return
	var left := part.position.x - whole.position.x if not flip else whole.end.x - part.end.x
	var from := Rect2(Vector2(left, part.position.y - whole.position.y) * px, part.size * px)
	if flip:
		item.draw_set_transform_matrix(_at * Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2(part.position.x * 2.0 + part.size.x, 0)))
	item.draw_texture_rect_region(tex, part, from, Color(1, 1, 1, minf(1.0, alpha)))
	if flip:
		item.draw_set_transform_matrix(_at)


## Peça de madeira esticada só no meio. As bordas da arte medem `margins` px em `lake_art.json`; `k` diminui as bordas junto.
func nine(id: String, x: float, y: float, w: float, h: float, k := 1.0) -> void:
	var tex := LakeArt.tex(id)
	if tex == null:
		return
	var style: StyleBoxTexture = _nines.get(id)
	if style == null or style.texture != tex:
		style = StyleBoxTexture.new()
		style.texture = tex
		style.set_texture_margin_all(float(LakeArt.meta(id).get("margins", [30])[0]))
		_nines[id] = style
	var m := style.texture_margin_left
	var s := minf(k / LakeArt.PX, minf(w, h) / (2.0 * m))  # peça baixinha: as bordas diminuem até caber
	style.modulate_color = Color(1, 1, 1, minf(1.0, alpha))
	item.draw_set_transform_matrix(_at.translated_local(Vector2(x, y)).scaled_local(Vector2(s, s)))
	item.draw_style_box(style, Rect2(0, 0, w / s, h / s))
	item.draw_set_transform_matrix(_at)


## Fita com textura: `top[i]` e `bottom[i]` são as duas bordas em cada passo e `us[i]` (0..1) o ponto da textura na horizontal.
## Uma chamada só para a vara curva e para o peixe que ondula.
func ribbon(id: String, top: PackedVector2Array, bottom: PackedVector2Array, us: PackedFloat32Array, tint := Color.WHITE) -> void:
	var tex := LakeArt.tex(id)
	var n := top.size()
	if tex == null or n < 2:
		return
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	points.resize(n * 2)
	uvs.resize(n * 2)
	indices.resize((n - 1) * 6)
	for i in n:
		points[i * 2] = top[i]
		points[i * 2 + 1] = bottom[i]
		uvs[i * 2] = Vector2(us[i], 0.0)
		uvs[i * 2 + 1] = Vector2(us[i], 1.0)
		if i < n - 1:
			var a := i * 2
			var b := i * 6
			indices[b] = a
			indices[b + 1] = a + 1
			indices[b + 2] = a + 2
			indices[b + 3] = a + 1
			indices[b + 4] = a + 3
			indices[b + 5] = a + 2
	RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(), indices, points,
			PackedColorArray([Color(tint.r, tint.g, tint.b, tint.a * minf(1.0, alpha))]), uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


## Pedaço de uma peça dentro de um polígono (px da arte), no tamanho natural e com a âncora em (0, 0): é o `clip` do canvas.
func cut_out(id: String, polygon: PackedVector2Array, anchor: Vector2) -> void:
	var tex := LakeArt.tex(id)
	if tex == null:
		return
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var whole := Vector2(tex.get_width(), tex.get_height())
	for p in polygon:
		points.append(p / LakeArt.PX - anchor)
		uvs.append(p / whole)
	item.draw_colored_polygon(points, Color(1, 1, 1, minf(1.0, alpha)), uvs, tex)


## Imagem cobrindo um retângulo de cantos redondos (como `object-fit: cover`); `focus` = que altura da imagem fica à mostra (0..1).
func window(id: String, x: float, y: float, w: float, h: float, r: float, zoom_w := 0.0, focus := 0.35) -> void:
	var tex := LakeArt.tex(id)
	if tex == null:
		return
	var aw := tex.get_width() / LakeArt.PX
	var ah := tex.get_height() / LakeArt.PX
	var k := maxf(maxf(zoom_w, w) / aw, h / ah)
	var from := Vector2(x + w * 0.5 - aw * k * 0.5, y + (h - ah * k) * focus)
	var points := round_points(x, y, w, h, r)
	var uvs := PackedVector2Array()
	for p in points:
		uvs.append((p - from) / Vector2(aw * k, ah * k))
	item.draw_colored_polygon(points, Color(1, 1, 1, minf(1.0, alpha)), uvs, tex)


# --- Água e margem (pedaços de `water.webp` e `shore.webp`) ---------------------------------------------------------

## A lagoa inteira: 360 x 1200 u, com a superfície em `top`. Só o que aparece até `height` é desenhado.
func water(top: float, height: float) -> void:
	var y0 := maxf(0.0, top)
	var y1 := minf(height, top + 1200.0)
	if y1 > y0:
		picture("water", Rect2(51.0, (y0 - top) * 2.56, 922.0, (y1 - y0) * 2.56), Rect2(0.0, y0, 360.0, y1 - y0))


## A água da briga num fundo ("raso", "meio", "fundo"), da superfície até embaixo.
func fight_water(band: String, surface: float, height: float) -> void:
	var from := float({"raso": 0.0, "meio": 860.0, "fundo": 1500.0}[band])
	var tall := maxf(1560.0 / 1024.0 * 360.0, height - surface)
	picture("water", Rect2(0.0, from, 1024.0, 1560.0), Rect2(0.0, surface, 360.0, tall))


## Céu e margem, terminando na superfície (330 u de altura).
func shore(surface: float) -> void:
	picture("shore", Rect2(406.9, 0.0, 970.9, 890.0), Rect2(0.0, surface - 330.0, 360.0, 330.0))


## O deque: a ponta dele fica em (122, superfície - 62).
func jetty(surface: float) -> void:
	var end := LakeArt.anchor("jetty", "end")
	var s := LakeArt.size("jetty")
	image("jetty", 122.0 - end.x, surface - 62.0 - end.y, s.x, s.y)


# --- Formas ---------------------------------------------------------------------------------------------------------

func _tone(color: Color) -> Color:
	return Color(color.r, color.g, color.b, color.a * minf(1.0, alpha))


func disc(x: float, y: float, r: float, color: Color) -> void:
	if r <= 0.05 or color.a * alpha <= 0.004:
		return
	if _disc == null:
		_disc = _make_disc()
	var side := r * DISC_PX / (DISC_PX - 4.0)
	item.draw_texture_rect(_disc, Rect2(x - side, y - side, side * 2.0, side * 2.0), false, _tone(color))


## Anel inteiro ou um pedaço dele (com as pontas redondas).
func ring(x: float, y: float, r: float, width: float, color: Color, from := 0.0, to := TAU, caps := true) -> void:
	if r <= 0.1 or color.a * alpha <= 0.004:
		return
	var whole := absf(to - from) >= TAU - 0.001
	if whole and r <= HOOP_MAX:
		var thick := clampi(roundi(width / r * 10.0), 1, 10)
		var side := r * (1.0 + thick * 0.05) * HOOP_PX / (HOOP_PX - 4.0)
		item.draw_texture_rect(_hoop(thick), Rect2(x - side, y - side, side * 2.0, side * 2.0), false, _tone(color))
		return
	var points := clampi(ceili(r * absf(to - from) / 4.0), 8, 72)
	item.draw_arc(Vector2(x, y), r, from, to, points + 1, _tone(color), width, true)
	if caps and not whole and color.a * alpha > 0.9:
		disc(x + cos(from) * r, y + sin(from) * r, width * 0.5, color)
		disc(x + cos(to) * r, y + sin(to) * r, width * 0.5, color)


func oval(x: float, y: float, rx: float, ry: float, width: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 49:
		points.append(Vector2(x + cos(TAU * i / 48.0) * rx, y + sin(TAU * i / 48.0) * ry))
	item.draw_polyline(points, _tone(color), width, true)


func oval_fill(x: float, y: float, rx: float, ry: float, color: Color) -> void:
	if _disc == null:
		_disc = _make_disc()
	item.draw_texture_rect(_disc, Rect2(x - rx, y - ry, rx * 2.0, ry * 2.0), false, _tone(color))


## Caminho (`path` + `stroke`): emendas e pontas redondas.
func line(points: PackedVector2Array, width: float, color: Color, caps := true) -> void:
	if points.size() < 2 or color.a * alpha <= 0.004:
		return
	var tone := _tone(color)
	if points.size() == 2:
		item.draw_line(points[0], points[1], tone, width, true)
	else:
		item.draw_polyline(points, tone, width, true)
	if caps and tone.a > 0.9 and width > 1.6:  # transparente, a ponta somaria com a linha
		disc(points[0].x, points[0].y, width * 0.5, color)
		disc(points[-1].x, points[-1].y, width * 0.5, color)


func segment(x0: float, y0: float, x1: float, y1: float, width: float, color: Color, caps := true) -> void:
	line(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1)]), width, color, caps)


## Vários riscos soltos (dois pontos cada) da mesma cor e largura, numa chamada só.
func strokes(points: PackedVector2Array, width: float, color: Color) -> void:
	if points.size() > 1 and color.a * alpha > 0.004:
		item.draw_multiline(points, _tone(color), width, true)


func poly(points: PackedVector2Array, color: Color) -> void:
	item.draw_colored_polygon(points, _tone(color))


func rect(x: float, y: float, w: float, h: float, color: Color) -> void:
	item.draw_rect(Rect2(x, y, w, h), _tone(color))


## Retângulo de cantos redondos: `fill` (transparente = só a borda) e borda por dentro/fora como no `stroke` do canvas.
func box(x: float, y: float, w: float, h: float, r: float, fill: Color, width := 0.0, edge := Color.TRANSPARENT) -> void:
	var a := snappedf(minf(1.0, alpha), 0.05)
	if a <= 0.0:
		return
	var key := [r, fill, width, edge, a].hash()
	var style: StyleBoxFlat = _boxes.get(key)
	if style == null:
		style = StyleBoxFlat.new()
		style.bg_color = Color(fill, fill.a * a)
		style.draw_center = fill.a > 0.0
		style.border_color = Color(edge, edge.a * a)
		style.border_blend = false
		style.anti_aliasing_size = 0.7
		style.corner_detail = 8
		style.set_corner_radius_all(roundi(r + width * 0.5))
		style.set_border_width_all(roundi(width))
		_boxes[key] = style
	item.draw_style_box(style, Rect2(x - width * 0.5, y - width * 0.5, w + width, h + width))


static func round_points(x: float, y: float, w: float, h: float, r: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	r = minf(r, minf(w, h) * 0.5)
	for corner in 4:
		var center := Vector2(x + (w - r if corner in [0, 3] else r), y + (h - r if corner in [0, 1] else r))
		for i in 6:
			points.append(center + Vector2.from_angle(PI * 0.5 * corner + PI * 0.1 * i) * r)
	return points


## Brilho redondo pronto (nada de sombra desenhada na hora).
func glow(kind: String, x: float, y: float, r: float, a: float) -> void:
	alpha = 1.0
	if a <= 0.01 or r <= 0.5:
		return
	var def: Array = GLOWS[kind]
	var color: Color = def[0]
	item.draw_texture_rect(_halo(float(def[1])), Rect2(x - r, y - r, r * 2.0, r * 2.0), false, Color(color.r, color.g, color.b, minf(1.0, a)))


## Banho vermelho subindo da base da tela.
func red_bath(top: float, height: float, a: float) -> void:
	var tone := Color8(237, 41, 31)
	var y := [top, top + (height - top) * 0.4, height]
	var colors := [Color(tone, 0.0), Color(tone, 0.5 * a), Color(Color8(196, 18, 18), 0.76 * a)]
	for i in 2:
		item.draw_polygon(PackedVector2Array([Vector2(0, y[i]), Vector2(360, y[i]), Vector2(360, y[i + 1]), Vector2(0, y[i + 1])]),
				PackedColorArray([colors[i], colors[i], colors[i + 1], colors[i + 1]]))


# --- Texto ----------------------------------------------------------------------------------------------------------

static func font() -> Font:
	if _font == null:
		_font = load(FONT) as Font
	return _font


static func text_width(value: String, px: float) -> float:
	return font().get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px)).x


## As letras grandes são sempre as do tamanho `BIG`, ampliadas ou encolhidas pelo desenho: letra em tamanho novo é criada na
## hora e engasga (o número dos toques muda de tamanho a cada quadro). `LakeWarm` cria todas antes de a lagoa aparecer.
const BIG := 40
const BIG_EDGE := 9


## Texto com o meio da altura em `y`. `align`: "center" (padrão) ou "left". Encolhe para caber em `max_w`; `halo` = contorno em u.
func text(value: String, x: float, y: float, px: float, color: Color, align := "center", halo := 0.0, halo_color := INK, max_w := 0.0) -> void:
	var big := px > 20.0
	var size := BIG if big else roundi(px)
	var wide := text_width(value, size)
	var k := px / size
	if max_w > 0.0 and wide * k > max_w:
		k = max_w / wide
	var at := Vector2(-wide * 0.5 if align == "center" else 0.0, _middle(size))
	item.draw_set_transform_matrix(_at.translated_local(Vector2(x, y)).scaled_local(Vector2(k, k)))
	if halo > 0.0:
		var edge := (BIG_EDGE if halo / k > 7.5 else BIG_EDGE - 3) if big else roundi(halo / k)
		item.draw_string_outline(font(), at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, edge, _tone(halo_color))
	item.draw_string(font(), at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, _tone(color))
	item.draw_set_transform_matrix(_at)


## A palavra grande da vez (centrada na tela), com contorno grosso e um dedo de sombra; comprida demais, diminui.
func word(value: String, color: Color, y: float, pop := 1.0, max_w := 0.0, x := 180.0) -> void:
	alpha = 1.0
	var fit := 1.0 if value.length() < 12 else 31.0 / BIG
	var wide := text_width(value, BIG)
	var k := pop * fit
	if max_w > 0.0:
		k = minf(k, max_w / (wide + 22.0))
	var at := Vector2(-wide * 0.5, _middle(BIG))
	item.draw_set_transform_matrix(_at.translated_local(Vector2(x, y)).scaled_local(Vector2(k, k)))
	for drop in [3.0, 0.0]:
		item.draw_string_outline(font(), at + Vector2(0, drop), value, HORIZONTAL_ALIGNMENT_LEFT, -1, BIG, BIG_EDGE, INK)
	item.draw_string(font(), at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, BIG, color)
	item.draw_set_transform_matrix(_at)


## Cria as letras de `value` como as palavras e os números grandes vão usar.
func warm(value: String, at: Vector2) -> void:
	for edge: int in [BIG_EDGE, BIG_EDGE - 3] if value.is_valid_int() else [BIG_EDGE]:
		item.draw_string_outline(font(), at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, BIG, edge, INK)
	item.draw_string(font(), at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, BIG, INK)


static func _middle(size: int) -> float:
	return (font().get_ascent(size) - font().get_descent(size)) * 0.5


# --- Texturas prontas -----------------------------------------------------------------------------------------------

static func _make_disc() -> Texture2D:
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d"><circle cx="%d" cy="%d" r="%d" fill="#fff"/></svg>'
			% [DISC_PX, DISC_PX, DISC_PX / 2, DISC_PX / 2, DISC_PX / 2 - 2])
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _hoop(thick: int) -> Texture2D:
	if not _hoops.has(thick):
		var r := (HOOP_PX * 0.5 - 2.0) / (1.0 + thick * 0.05)
		var image := Image.new()
		image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d"><circle cx="%d" cy="%d" r="%.2f" fill="none" stroke="#fff" stroke-width="%.2f"/></svg>'
				% [HOOP_PX, HOOP_PX, HOOP_PX / 2, HOOP_PX / 2, r, r * thick * 0.1])
		image.fix_alpha_edges()
		image.generate_mipmaps()
		_hoops[thick] = ImageTexture.create_from_image(image)
	return _hoops[thick]


static func _halo(core: float) -> Texture2D:
	if not _halos.has(core):
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, core, 1.0])
		ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.0)])
		var tex := GradientTexture2D.new()
		tex.gradient = ramp
		tex.width = 128
		tex.height = 128
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		_halos[core] = tex
	return _halos[core]


## Solta o que o pincel guardou (ao sair da lagoa).
static func release() -> void:
	_disc = null
	_hoops.clear()
	_halos.clear()
	_boxes.clear()
	_nines.clear()
