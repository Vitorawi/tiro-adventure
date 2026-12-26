class_name NotebookRoom
extends Control
## O cantinho de leitura atrás do livro: a parede com a estante, as luzinhas que piscam e os bilhetes de quem está pedindo
## alguma coisa. Só desenho; tocar num bilhete avisa por `noted`.

signal noted(id: String)

const LIGHTS := [[62, 22], [87, 29], [101, 20], [127, 14], [184, 11], [212, 23], [241, 29], [268, 22], [286, 13], [310, 32]]
const NOTES := [[86, 17], [152, 20], [205, 26]]
const NOTE := "res://assets/sprites/ui/kitchen/note.png"

var notes: Array[Control] = []
var _wall: TextureRect
var _glow: Glow
var _line: Control  # o varal dos bilhetes
var _anim := HomeAnim.new()
var _clock := 0.0
var _away := false


## Luzinhas e poeirinha dourada, somadas por cima da parede.
class Glow:
	extends Control
	var t := 0.0
	var shift := 0.0

	func _init() -> void:
		name = "Lights"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add

	func _draw() -> void:
		var soft := NotebookKit.soft_disc()
		for i in LIGHTS.size():
			var beat := 2.4 + (i * 37 % 19) / 10.0
			var bright := 0.42 + 0.36 * sin(t * TAU / beat + i * 1.7)
			var at := Vector2(LIGHTS[i][0] + shift, LIGHTS[i][1])
			draw_texture_rect(soft, Rect2(at - Vector2(22, 22), Vector2(44, 44)), false, Color(1.0, 0.78, 0.36, bright * 0.62))
			draw_texture_rect(soft, Rect2(at - Vector2(8, 8), Vector2(16, 16)), false, Color(1.0, 0.93, 0.7, bright))
		for k in 9:
			var way := fposmod(t / (6.0 + k % 4) + k * 0.137, 1.0)
			var at := Vector2(90 + (k * 47) % 190 + shift + sin(way * 5.0 + k) * 7.0, 90 + (k * 31) % 120 - way * 74.0)
			var side := (2.0 + k % 3) * 2.2
			draw_texture_rect(soft, Rect2(at - Vector2.ONE * side / 2.0, Vector2.ONE * side), false, Color(1.0, 0.95, 0.77, sin(way * PI) * 0.8))


func _init() -> void:
	name = "Room"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wall = NotebookKit.pic(self, NotebookKit.art("room.webp"), Rect2(), "Wall")
	_wall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_glow = Glow.new()
	add_child(_glow)
	_line = NotebookKit.group(self, "Notes")
	add_child(_anim)


## `wide` = largura da tela na régua de 360; `low` = até onde a parede precisa chegar.
func layout(wide: float, low: float) -> void:
	size = Vector2(wide, maxf(332.0, low))
	var k := maxf(wide / 360.0, size.y / 332.0)
	_wall.size = Vector2(360, 332) * k
	_wall.position = Vector2((wide - _wall.size.x) / 2.0, 0)
	_glow.shift = (wide - 360.0) / 2.0
	_glow.size = size
	_line.size = Vector2(360, 120)
	_line.position.x = _glow.shift


## Com o livro aberto, a parede atrás dele não aparece: só é pintada até `y`. 0 = inteira.
func trim(y: float) -> void:
	clip_contents = y > 0.0
	size.y = y if y > 0.0 else _glow.size.y


func _process(delta: float) -> void:
	if Motion.reduced or not is_visible_in_tree():
		return
	_clock += delta
	_glow.t = _clock
	_glow.queue_redraw()
	for i in notes.size():
		notes[i].rotation_degrees = [-3.0, 2.0, -1.0][i] + 2.6 * sin(_clock * TAU / 6.8 + i * 1.9)


# --- Bilhetes --------------------------------------------------------------------------------------

func fill_notes(asks: Dictionary, wide: float) -> void:
	for note: Control in notes:
		note.queue_free()
	notes.clear()
	for id: String in asks:
		if notes.size() >= NOTES.size():
			break
		var spot: Array = NOTES[notes.size()]
		var box := Rect2(spot[0], spot[1] - 8.0, wide, wide * 1.42)
		var note := NotebookKit.tap(_line, "Note_" + id, box, func() -> void: noted.emit(id))
		note.pivot_offset = Vector2(wide / 2.0, box.size.y * 0.04)
		NotebookKit.fill(note, KitchenFx.art(NOTE), Rect2(Vector2.ZERO, box.size), "Paper")
		var side := wide * 0.66
		var pic := NotebookKit.pic(note, NotebookModel.picture(id), Rect2(wide / 2.0 - side / 2.0, box.size.y * 0.56 - side / 2.0, side, side), "Wanted") as InkPic
		pic.part = 1.0 if NotebookModel.known(id) else 0.0
		var face := wide * 0.46
		NotebookKit.pic(note, NotebookModel.face(str(asks[id].npc)), Rect2(wide - face * 0.86, box.size.y - face * 0.92, face, face), "Asker")
		notes.append(note)
	if _away:
		_line.position.y = -110.0


func drop_notes(delay_ms: float) -> void:
	for i in notes.size():
		var note := notes[i]
		var y := note.position.y
		note.position.y = y - 120.0
		_anim.run("note_%d" % i, 620, func(p: float) -> void:
			if is_instance_valid(note): note.position.y = y - 120.0 * (1.0 - p), [0.3, 1.5, 0.5, 1.0], delay_ms + i * 120.0)


## Sobe os bilhetes para o balão da fala caber, e desce de novo.
func hush_notes(away: bool, ms: float = 420.0) -> void:
	if away == _away:
		return
	_away = away
	var from := _line.position.y
	var to := -110.0 if away else 0.0
	_anim.run("line", ms, func(p: float) -> void: _line.position.y = lerpf(from, to, p), HomeAnim.EASE)
