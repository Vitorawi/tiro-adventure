extends Control
## A bancadinha da lagoa: enquanto a pessoa mira, três botões grandes com o que vai na linha (Vara · Isca · Ajuda).
## Tocar abre só aquela escolha (`tackle_box.gd`). Nós (testes): `Bench_rod`, `Bench_bait`, `Bench_piece`, todos com os
## metas `value` (o nome escrito) e `star` (sugestão para o peixe procurado).

const KINDS := ["rod", "bait", "piece"]
const TITLE := {"rod": "Vara", "bait": "Isca", "piece": "Ajuda"}
const W := 108.0
const H := 86.0
const GAP := 8.0
const SAFE := 30.0        ## a barrinha de baixo do iPhone
const PAPER := Color("fff3d6")
const WOOD := Color("9a6430")
const WOOD_DARK := Color("5a3414")
const INK := Color("4a2408")
const SOFT := Color("8a5a2c")
const RED := Color("c0392b")
const SUN := Color("ffd93b")

var game: LakeGame
var buttons := {}
var _font: Font
var _time := 0.0
var _height := 780.0
## Textura carregada dentro do `_draw` precisa ficar guardada, senão sai branca.
var _icons := {}


func setup(p_game: LakeGame, k: float, height_u: float) -> void:
	game = p_game
	_height = height_u
	scale = Vector2.ONE * k
	size = Vector2(360.0, height_u)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if buttons.is_empty():
		_font = load(HomeUi.FONT) as Font
		for kind: String in KINDS:
			var button := BagUi.plain_button(game.open_box.bind(kind))
			button.name = "Bench_" + kind
			button.custom_minimum_size = Vector2(W, H)
			button.size = Vector2(W, H)
			button.draw.connect(_draw_button.bind(button, kind))
			button.button_down.connect(button.queue_redraw)
			button.button_up.connect(button.queue_redraw)
			add_child(button)
			buttons[kind] = button
	var left := (360.0 - W * 3.0 - GAP * 2.0) * 0.5
	for i in 3:
		var button: Button = buttons[KINDS[i]]
		button.position = Vector2(left + i * (W + GAP), _height - SAFE - H)
		button.pivot_offset = button.size * 0.5


## Centro do botão em coordenadas da lagoa (u), para o item voar até ele.
func spot(kind: String) -> Vector2:
	var button: Button = buttons[kind]
	return button.position + button.size * 0.5


func rect_u(kind: String) -> Rect2:
	var button: Button = buttons[kind]
	return Rect2(button.position, button.size)


## Toque em cima da bancadinha nunca lança a linha.
func blocks(at: Vector2) -> bool:
	return visible and Rect2(0, _height - SAFE - H - 10.0, 360.0, H + SAFE + 10.0).has_point(at)


func value_of(kind: String) -> String:
	match kind:
		"rod":
			return TackleKit.name_of("rod", GameState.current_rod())
		"bait":
			var bait := GameState.fishing.bait
			if bait == "" or GameState.inventory.count(bait) <= 0:
				return "Acabou!"
			return "%s ×%d" % [TackleKit.name_of("bait", bait).get_slice(" ", 0), GameState.inventory.count(bait)]
	return TackleKit.name_of("piece", GameState.fishing.piece)


func tick(delta: float) -> void:
	_time += delta
	if visible:
		refresh()


func refresh() -> void:
	var wanted := TackleKit.suggestion(LakeGame.interest)
	for kind: String in KINDS:
		var button: Button = buttons[kind]
		button.set_meta("value", value_of(kind))
		button.set_meta("star", wanted.has(kind))
		button.queue_redraw()


func _draw_button(button: Button, kind: String) -> void:
	if GameState.current_rod() == "":
		return
	var value := str(button.get_meta("value", value_of(kind)))
	var empty := value == "Acabou!"
	var down := button.is_pressed()
	var sink := 4.0 if down else 0.0
	var pulse := 0.0 if Motion.reduced or not empty else 0.5 + 0.5 * sin(_time * 6.0)
	var box := StyleBoxFlat.new()
	box.bg_color = WOOD_DARK
	box.set_corner_radius_all(18)
	box.shadow_color = Color(0.03, 0.05, 0.1, 0.4)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0, 3)
	button.draw_style_box(box, Rect2(0, 4, W, H - 4))
	box.shadow_size = 0
	box.bg_color = Color("ffd9cf").lerp(Color("ffb3a4"), pulse) if empty else PAPER
	box.border_color = RED if empty else WOOD
	box.set_border_width_all(4)
	button.draw_style_box(box, Rect2(0, sink, W, H - 6))
	_text(button, Vector2(W * 0.5, 14 + sink), str(TITLE[kind]), 13, SOFT, W - 34.0)
	var id := GameState.current_rod() if kind == "rod" else (GameState.fishing.bait if kind == "bait" else GameState.fishing.piece)
	if kind == "bait" and id == "":
		id = "bait_worm"
	var key := kind + ":" + id
	if not _icons.has(key):
		_icons[key] = TackleKit.icon_of(kind, id)
	var icon: Texture2D = _icons[key]
	var area := Vector2(58, 36)
	var unit := minf(area.x / icon.get_width(), area.y / icon.get_height())
	var drawn := icon.get_size() * unit
	button.draw_texture_rect(icon, Rect2(Vector2(W * 0.5, 42 + sink) - drawn * 0.5, drawn), false,
			Color(1, 1, 1, 0.35 if kind == "piece" and id == "" else 1.0))
	_text(button, Vector2(W * 0.5, 67 + sink), value, 15, RED if empty else INK, W - 14.0)
	# Selinho de trocar: duas setinhas.
	var at := Vector2(W - 13.0, 13.0 + sink)
	button.draw_circle(at, 10.0, SUN, true, -1.0, true)
	button.draw_arc(at, 10.0, 0.0, TAU, 24, WOOD_DARK, 1.6, true)
	for side: float in [-1.0, 1.0]:
		var y := at.y + side * 3.2
		button.draw_line(Vector2(at.x - 5.0, y), Vector2(at.x + 5.0, y), INK, 1.8, true)
		var tip := Vector2(at.x + side * 5.5, y)
		button.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-side * 4.0, -3.2), tip + Vector2(-side * 4.0, 3.2)]), INK)
	if kind == "piece" and GameState.fishing.piece == "" and not GameState.fishing.pieces.is_empty():
		var plus := Vector2(W * 0.5 + 30.0, 46 + sink)
		button.draw_circle(plus, 10.0, Color("3faa46"), true, -1.0, true)
		button.draw_line(plus - Vector2(5, 0), plus + Vector2(5, 0), Color.WHITE, 3.0)
		button.draw_line(plus - Vector2(0, 5), plus + Vector2(0, 5), Color.WHITE, 3.0)
	if bool(button.get_meta("star", false)):
		var beat := 1.0 if Motion.reduced else 1.0 + 0.12 * sin(_time * 6.0)
		var center := Vector2(14, 10 + sink)
		var points := PackedVector2Array()
		for i in 10:
			points.append(center + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * (13.0 if i % 2 == 0 else 6.0) * beat)
		button.draw_colored_polygon(points, SUN)
		points.append(points[0])
		button.draw_polyline(points, WOOD_DARK, 1.6, true)


func _text(button: Button, at: Vector2, text: String, px: int, color: Color, room: float) -> void:
	var size_px := px
	while size_px > 12 and _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > room:
		size_px -= 1
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	button.draw_string(_font, Vector2(at.x - width * 0.5, at.y + size_px * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
