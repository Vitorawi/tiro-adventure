class_name LakeTutorial
extends Control
## A vovó na lagoa: na primeira pescaria, um balão de madeira no lugar da caixa de iscas até a isca entrar na água. O
## gesto em si quem ensina é a própria cena. A fala dela no primeiro peixe é do cartão. Nó: `GuideBalloon`.

const SAYS := "Vamos pescar! Leve a isca até um peixe."
const TALL := 100.0

var game: LakeGame
var _pen := LakePen.new()
var _balloon: Control


func setup(p_game: LakeGame) -> void:
	game = p_game
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A pessoa encostou o dedo na cena.
func touched() -> void:
	pass


## O cartão do fim apareceu.
func card(_outcome: Dictionary) -> void:
	if _balloon != null:
		_balloon.visible = false


func tick(_delta: float) -> void:
	var run := game.run
	var on := game.tutorial and game.phase == "play" and run != null and run.state == "lake" and run.lake.phase == "air"
	if on and _balloon == null:
		_build()
	if _balloon == null:
		return
	_balloon.visible = on
	if on:
		var k := game.scale_u()
		_balloon.scale = Vector2.ONE * k
		_balloon.position = game.to_screen(Vector2(8.0, game.scene.height - game.scene.safe_bottom - TALL - 8.0)) - game.global_position


func _build() -> void:
	_balloon = Control.new()
	_balloon.name = "GuideBalloon"
	_balloon.size = Vector2(344.0, TALL)
	_balloon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balloon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_balloon.draw.connect(func() -> void:
		_pen.begin(_balloon)
		_pen.nine("wood_box", 0.0, 0.0, _balloon.size.x, TALL, LakeHelps.BOX_K))
	add_child(_balloon)
	var face := TextureRect.new()
	face.texture = ProgressionUi.npc_portrait("bloblo")
	var frame := StepCardUi.portrait_frame(face, 72.0, "GuideFace")
	frame.position = Vector2(16.0, (TALL - 72.0) * 0.5)
	frame.size = Vector2(72, 72)
	_balloon.add_child(frame)
	LakeWindow.txt(_balloon, SAYS, Rect2(98, 16, 230, TALL - 32.0), 19, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 3, "GuideText")
