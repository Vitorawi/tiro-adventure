class_name MapArt
extends RefCounted
## O mapa vivo: onde fica cada lugar, a estrada, o rio, as curvas de movimento e os desenhos.
## Tudo é medido numa folha de 360 de largura (o `Stage` do `WorldSelector`); a arte vem de `tools/mapa_art.py`.

const DIR := "res://assets/sprites/ui/map/"
const WIDTH := 360.0
const TALL := 778.0               # altura em que a paisagem foi composta
const LOW := 706.0                # mais baixo que isto a folha encolhe por igual
const HIGH := 860.0
const GROUND := Vector2(360.0, 360.0 * 2352.0 / 1088.0)
const UNIT := 360.0 / 925.0       # a paisagem foi medida em 925 de largura
const INK := Color("5a3418")
const EDGE := Color("6b3a18")
const RING := Vector2(66.0, 37.0) # a estradinha em volta de cada lugar

## Na ordem da estrada. `center`: meio da clareira; `sheet`: caixa do desenho na folha de origem; `wide`: largura na tela;
## `foot`: ponto do anel (graus) onde o Tiro fica parado; `tall`: altura do desenho.
const PLACES := {
	"house": {"center": Vector2(240, 1530), "sheet": Rect2(30, 38, 963, 931), "wide": 134.0, "foot": 38.0},
	"farm": {"center": Vector2(673, 1307), "sheet": Rect2(510, 51, 503, 435), "wide": 143.4, "foot": 140.0},
	"park": {"center": Vector2(255, 1041), "sheet": Rect2(1041, 70, 487, 426), "wide": 138.8, "foot": 42.0},
	"nature": {"center": Vector2(677, 795), "sheet": Rect2(9, 506, 492, 448), "wide": 140.2, "foot": 138.0},
	"village": {"center": Vector2(277, 538), "sheet": Rect2(523, 526, 532, 421), "wide": 151.6, "foot": 44.0},
}
## As pontes entre um anel e o seguinte: sai do grau `from` de um, entra no grau `to` do outro.
const BRIDGES: Array[Dictionary] = [
	{"from": 5.0, "to": 104.0, "points": [Vector2(410, 1528), Vector2(480, 1508), Vector2(545, 1480), Vector2(608, 1440), Vector2(648, 1398)]},
	{"from": 245.0, "to": 54.0, "points": [Vector2(590, 1214), Vector2(530, 1186), Vector2(466, 1158), Vector2(400, 1142), Vector2(345, 1112)]},
	{"from": -66.0, "to": 123.0, "points": [Vector2(325, 958), Vector2(390, 925), Vector2(455, 910), Vector2(512, 902), Vector2(562, 880), Vector2(612, 862)]},
	{"from": 257.0, "to": 57.0, "points": [Vector2(640, 712), Vector2(600, 690), Vector2(542, 656), Vector2(470, 644), Vector2(405, 622), Vector2(362, 602)]},
]
const RIVER: Array[Vector2] = [Vector2(925, 440), Vector2(780, 520), Vector2(640, 600), Vector2(530, 690), Vector2(448, 770),
	Vector2(470, 850), Vector2(532, 930), Vector2(545, 1000), Vector2(500, 1080), Vector2(445, 1180), Vector2(432, 1280),
	Vector2(470, 1370), Vector2(540, 1450), Vector2(610, 1545), Vector2(730, 1602), Vector2(925, 1650)]
const NAMES: Array[String] = ["terreno", "lugar_house", "lugar_farm", "lugar_park", "lugar_nature", "lugar_village", "rotor",
	"nuvem_0", "nuvem_1", "nuvem_2", "nuvem_3", "nuvem_4", "nuvem_5", "nuvem_6", "nuvem_7", "luz", "borboleta", "coleira",
	"etiqueta", "etiqueta_aqui", "aviso_pronto_1", "aviso_pronto_2", "aviso_pronto_3", "aviso_chama", "balao", "balao_bico"]

static var _kept: Dictionary = {}


## Desenho do mapa, guardado enquanto a aba Mapa estiver aberta.
static func tex(file: String) -> Texture2D:
	if not _kept.has(file):
		_kept[file] = load(DIR + file + (".webp" if file == "terreno" else ".png"))
	return _kept[file]


## O Tirinho que corre pela estrada.
static func dog(frame: int) -> Texture2D:
	var path := DogArt.mini(frame)
	if not _kept.has(path):
		_kept[path] = load(path)
	return _kept[path]


## Carrega o próximo desenho que falta; devolve falso quando já está tudo pronto.
static func warm_next() -> bool:
	for frame: int in DogArt.mini_frames():
		if not _kept.has(DogArt.mini(frame)):
			dog(frame)
			return true
	for file: String in NAMES:
		if not _kept.has(file):
			tex(file)
			return true
	return false


static func release() -> void:
	_kept.clear()


static func ids() -> Array[String]:
	var out: Array[String] = []
	out.assign(PLACES.keys())
	return out


## Meio da clareira na folha.
static func center(id: String) -> Vector2:
	return PLACES[id].center * UNIT


## Pé do desenho: o meio da borda de baixo.
static func base(id: String) -> Vector2:
	return center(id) + Vector2(0.0, 33.0)


static func size_of(id: String) -> Vector2:
	var sheet: Rect2 = PLACES[id].sheet
	return Vector2(PLACES[id].wide, PLACES[id].wide * sheet.size.y / sheet.size.x)


## Um ponto da folha de origem, medido a partir do pé do desenho.
static func spot(id: String, x: float, y: float) -> Vector2:
	var sheet: Rect2 = PLACES[id].sheet
	return Vector2(x - sheet.get_center().x, y - sheet.end.y) * (float(PLACES[id].wide) / sheet.size.x)


static func on_ring(id: String, degrees: float) -> Vector2:
	var turn := deg_to_rad(degrees)
	return center(id) + Vector2(cos(turn) * RING.x, 2.0 + sin(turn) * RING.y)


## O caminho de um lugar a outro pela estrada, de pé a pé.
static func road(from: String, to: String) -> Trail:
	var order := ids()
	var first := mini(order.find(from), order.find(to))
	var last := maxi(order.find(from), order.find(to))
	var points: Array[Vector2] = []
	for i in range(first, last):
		var bridge: Dictionary = BRIDGES[i]
		_arc(points, order[i], PLACES[order[i]].foot, bridge.from)
		for point: Vector2 in bridge.points:
			points.append(point * UNIT)
		_arc(points, order[i + 1], bridge.to, PLACES[order[i + 1]].foot)
	if order.find(from) > order.find(to):
		points.reverse()
	return Trail.new(points)


static func river() -> Trail:
	var points: Array[Vector2] = []
	for point: Vector2 in RIVER:
		points.append(point * UNIT)
	return Trail.new(points)


static func _arc(points: Array[Vector2], id: String, from: float, to: float) -> void:
	var steps := maxi(2, ceili(absf(to - from) / 9.0))
	for i in steps + 1:
		points.append(on_ring(id, lerpf(from, to, float(i) / steps)))


# --- Curvas ---

static func leave(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)


static func travel(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return 4.0 * t * t * t if t < 0.5 else 1.0 - pow(-2.0 * t + 2.0, 3.0) / 2.0


## Passa um pouco do ponto e volta.
static func spring(t: float) -> float:
	if t <= 0.0:
		return 0.0
	if t >= 1.0:
		return 1.0
	return 1.0 + 2.1 * pow(t - 1.0, 3.0) + 1.1 * pow(t - 1.0, 2.0)


## Sobe e desce.
static func hill(t: float) -> float:
	return sin(clampf(t, 0.0, 1.0) * PI)


## Que pedaço de `from` a `to` já passou.
static func part(t: float, from: float, to: float) -> float:
	return clampf((t - from) / (to - from), 0.0, 1.0)


## Número fixo de 0 a 1 para cada índice.
static func seeded(i: float) -> float:
	return fposmod(sin(i * 127.1 + 311.7) * 43758.5453, 1.0)


# --- Pincel ---

static func font() -> Font:
	return load(HomeUi.FONT) as Font


## Desenho centrado em `at`, com `wide` de largura.
static func stamp(canvas: CanvasItem, file: String, at: Vector2, wide: float, tint: Color = Color.WHITE) -> void:
	var art := tex(file)
	var box := Vector2(wide, wide * art.get_height() / art.get_width())
	canvas.draw_texture_rect(art, Rect2(at - box / 2.0, box), false, tint)


## Luz redonda que some na borda: sombra no chão, névoa, sol e brilho.
static func glow(canvas: CanvasItem, at: Vector2, radius: Vector2, tint: Color) -> void:
	canvas.draw_texture_rect(tex("luz"), Rect2(at - radius, radius * 2.0), false, tint)


static func shadow(canvas: CanvasItem, at: Vector2, radius: Vector2, strength: float) -> void:
	glow(canvas, at, radius, Color(0.19, 0.13, 0.08, strength))


static func wide_of(text: String, px: int) -> float:
	return font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## Texto com o meio em `at` (`align` −1 = começa em `at`).
static func write(canvas: CanvasItem, text: String, at: Vector2, px: int, tint: Color = INK, edge: Color = Color.TRANSPARENT, align: int = 0) -> void:
	var letters := font()
	var from := at + Vector2(0.0 if align < 0 else -wide_of(text, px) / 2.0, (letters.get_ascent(px) - letters.get_descent(px)) / 2.0)
	if edge.a > 0.0:
		canvas.draw_string_outline(letters, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, roundi(px * 0.3), edge)
	canvas.draw_string(letters, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


## Desenho de borda fixa esticado em três partes (só na largura). `side`: borda, em pontos da imagem.
static func stretch(canvas: CanvasItem, file: String, box: Rect2, side: float, tint: Color = Color.WHITE) -> void:
	var art := tex(file)
	var full := art.get_size()
	var k := box.size.y / full.y
	var cap := minf(side * k, box.size.x / 2.0)
	var spans: Array[Rect2] = [Rect2(0, 0, side, full.y), Rect2(side, 0, full.x - side * 2.0, full.y), Rect2(full.x - side, 0, side, full.y)]
	var from: Array[float] = [0.0, cap, box.size.x - cap]
	var wide: Array[float] = [cap, box.size.x - cap * 2.0, cap]
	for i in 3:
		if wide[i] > 0.0:
			canvas.draw_texture_rect_region(art, Rect2(box.position + Vector2(from[i], 0.0), Vector2(wide[i], box.size.y)), spans[i], tint)


## Etiqueta com o nome do lugar, centrada em `at`. Dourada = o Tiro está aqui.
static func tag(canvas: CanvasItem, text: String, at: Vector2, px: int, here: bool) -> void:
	var tall := 32.0 * px / 15.5
	var wide := wide_of(text, px) + px * 1.5 + 4.1 * px / 15.5
	stretch(canvas, "etiqueta_aqui" if here else "etiqueta", Rect2(at - Vector2(wide, tall) / 2.0, Vector2(wide, tall)), 48.0)
	write(canvas, text, at + Vector2(0.0, px * 0.04), px)


## Bolinha com um sinal: ✓ verde do que está pronto ou "!" vermelho de quem chama.
static func seal(canvas: CanvasItem, at: Vector2, radius: float, done: bool) -> void:
	canvas.draw_circle(at, radius + 1.7, EDGE, true, -1.0, true)
	canvas.draw_circle(at, radius, Palette.GO if done else Palette.ALERT, true, -1.0, true)
	if done:
		canvas.draw_polyline(PackedVector2Array([at + Vector2(-0.46, 0.04) * radius, at + Vector2(-0.1, 0.4) * radius,
			at + Vector2(0.5, -0.34) * radius]), Color.WHITE, radius * 0.32, true)
	else:
		canvas.draw_line(at + Vector2(0.0, -0.58) * radius, at + Vector2(0.0, 0.16) * radius, Color.WHITE, radius * 0.34, true)
		canvas.draw_circle(at + Vector2(0.0, 0.55) * radius, radius * 0.2, Color.WHITE, true, -1.0, true)


## O caminho medido: onde se está depois de andar `d`.
class Trail extends RefCounted:
	var points := PackedVector2Array()
	var marks := PackedFloat32Array()
	var total := 0.0

	func _init(raw: Array[Vector2]) -> void:
		for point: Vector2 in raw:
			if not points.is_empty():
				var step := points[-1].distance_to(point)
				if step < 0.5:
					continue
				total += step
			points.append(point)
			marks.append(total)

	func at(d: float) -> Vector2:
		d = clampf(d, 0.0, total)
		var i := clampi(marks.bsearch(d), 1, points.size() - 1)
		return points[i - 1].lerp(points[i], clampf((d - marks[i - 1]) / (marks[i] - marks[i - 1]), 0.0, 1.0))
