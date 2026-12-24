extends Control
## A primeira pesca com a vovó: uma frase por passo, mãozinha mostrando o gesto e o peixe esperando na hora do puxão.
## Passos salvos em `fishing.tutorial` (2 lançar, 3 pulinhos, 6 fisgar, 10 puxar, 11 recolher, 12 rede).
## Nós (testes): `GuideBalloon` (meta `text`, `phase`).

const FONT := "res://assets/fonts/font_wood.tres"
const PHRASES := {"aim": "Arraste e solte", "lure": "Dê pulinhos com a isca", "bite": "Toque agora!",
		"pull": "Puxe para o lado contrário", "reel": "Ele cansou: recolha!", "net": "Toque na rede!"}
const STEPS := {"aim": 2, "lure": 3, "bite": 6, "pull": 10, "reel": 11, "net": 12}

var game: LakeGame
var active := false
var phase := ""
## O puxão para o lado já foi aprendido nesta pescaria.
var pulled := false

var _balloon: Control
var _font: Font
var _face: Texture2D
var _time := 0.0
var _since := 0.0


func setup(p_game: LakeGame) -> void:
	game = p_game
	_font = load(FONT) as Font
	_face = ProgressionUi.npc_portrait("bloblo")
	z_index = 45
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_balloon = Control.new()
	_balloon.name = "GuideBalloon"
	_balloon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_balloon)
	visible = false


func start(on: bool) -> void:
	active = on
	pulled = false
	phase = ""
	visible = false


## O dedo encostou: a mãozinha some por um instante.
func touched() -> void:
	_since = 0.0


## O peixe espera enquanto o puxão para o lado não for feito.
func frozen(run: LakeFishing.Run) -> bool:
	if not active or pulled or run.state != "fight":
		return false
	var dir := _side(run)
	if dir == 0:
		return false
	if run.holding and run.fight.lean * float(dir) <= -0.5:
		pulled = true
		return false
	return true


func _side(run: LakeFishing.Run) -> int:
	# No aviso o peixe já espera: dá tempo de ler e puxar.
	if run.fight.warn_left > 0.0 and run.fight.warn_kind in ["run", "jerk", "wrap"]:
		return run.fight.warn_dir
	if run.fight.run_dir != 0 and run.fight.mood in ["run", "jerk", "wrap"]:
		return run.fight.run_dir
	return 0


func _phase_of(run: LakeFishing.Run) -> String:
	match run.state:
		"aim":
			return "aim"
		"lure", "nibble":
			return "lure"
		"bite":
			return "bite"
		"fight":
			if _side(run) != 0:
				return "pull"
			return "reel" if run.fight.mood == "tired" else ""
		"net":
			return "net"
	return ""


func tick(delta: float) -> void:
	if not active or game.run == null or game.stage == null or game.phase != "play" or game.confirming:
		visible = false
		return
	_time += delta
	_since += delta
	var next := _phase_of(game.run)
	if next != phase:
		phase = next
		_since = 0.0
		if phase != "":
			GameState.advance_fishing_tutorial(int(STEPS[phase]))
	visible = phase != ""
	if not visible:
		return
	scale = Vector2.ONE * game.stage.base_scale
	size = Vector2(360.0, game.stage.height_u)
	_balloon.set_meta("phase", phase)
	_balloon.set_meta("text", str(PHRASES[phase]))
	queue_redraw()


func _draw() -> void:
	if phase == "":
		return
	var h := size.y
	var text := str(PHRASES[phase])
	var width := minf(346.0, _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 92.0)
	var y := h - 214.0
	if phase in ["pull", "reel"]:
		y = h - 196.0
	elif phase == "net":
		y = h - 150.0
	var rect := Rect2(180.0 - width * 0.5, y, width, 56.0)
	_balloon.position = rect.position
	_balloon.size = rect.size
	var box := StyleBoxFlat.new()
	box.bg_color = Color("fff6dc")
	box.border_color = Color("8a5a2c")
	box.set_border_width_all(3)
	box.set_corner_radius_all(24)
	box.shadow_color = Color(0.05, 0.03, 0.0, 0.35)
	box.shadow_size = 4
	draw_style_box(box, rect)
	var face_at := rect.position + Vector2(30, 28)
	draw_circle(face_at, 27.0, Color("8a5a2c"), true, -1.0, true)
	draw_circle(face_at, 24.5, Color("ffe9b8"), true, -1.0, true)
	draw_texture_rect(_face, Rect2(face_at - Vector2(24, 24), Vector2(48, 48)), false)
	draw_string(_font, rect.position + Vector2(68, 35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("4a2408"))
	_draw_hand()


## A mãozinha faz o gesto em laço; some enquanto a pessoa está mexendo.
func _draw_hand() -> void:
	var run := game.run
	if run.holding and phase != "pull":
		return
	if _since < 0.35:
		return
	var k := 0.5 if Motion.reduced else fposmod(_time / 1.5, 1.0)
	var at := Vector2(180.0, size.y - 120.0)
	var press := 1.0
	match phase:
		"aim":
			var target := game.stage.to_view(Vector2(run.aim_x, 0.0))
			at = Vector2(100.0 + 140.0 * minf(1.0, k * 1.5), target.y + 110.0)
			press = 1.0 if k < 0.72 else 0.35
		"lure":
			at = Vector2(250.0, size.y - 330.0 - absf(sin(k * TAU)) * 46.0)
		"bite":
			at = game.stage.to_view(run.lure) + Vector2(26.0, 26.0 + (10.0 if k < 0.5 else 0.0))
			press = 0.8
		"pull":
			var want := -float(_side(run))
			at = Vector2(180.0 - want * 50.0 + want * 120.0 * minf(1.0, k * 1.4), size.y - 120.0)
		"reel":
			at = Vector2(196.0, size.y - 120.0 + (8.0 if k < 0.8 else 0.0))
		"net":
			at = game.stage.to_view(Vector2(run.net.center, 0.0)) + Vector2(8.0, 14.0 + (12.0 if k < 0.5 else 0.0))
	var texture := LakeArt.tex("hand")
	var unit := LakeArt.size("hand")
	var finger := LakeArt.anchor("hand", "finger")
	draw_texture_rect(texture, Rect2(at - finger * 0.9, unit * 0.9), false, Color(1, 1, 1, press))
	if press > 0.9:
		draw_arc(at, 16.0 + k * 8.0, 0.0, TAU, 28, Color(1, 1, 1, 1.0 - k), 3.0, true)
