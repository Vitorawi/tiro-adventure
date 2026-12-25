class_name LakeScene
extends Control
## A cena da pescaria, desenhada num nó só, em u (360 de largura; quem dá a escala é o `LakeGame`): a lagoa (`LakeLagoon`)
## e a briga (`LakeFight`), com o mesmo Tiro, as mesmas partículas e a mesma caixa de iscas. Porte de `tools/lab_briga`.
## Quem decide regra é o motor (`LakeFishing.Run`); aqui só se anda o relógio, leva o dedo até ele e desenha.

const SAFE_BOTTOM := 26.0  ## a barrinha de baixo do celular (só em tela comprida)
const FRAME_UP := 215.0  ## centro do quadro da patinha: altura - isto
const NO_FINGER := -99

var game: LakeGame
var run: LakeFishing.Run
var mode := "lake"  ## lake | fight | over (a briga acabou e a festa está passando)

var pen := LakePen.new()
var fx := LakeFx.new()
var pup := LakePup.new()
var bench: LakeBench
var lagoon: LakeLagoon
var fight: LakeFight

var height := 780.0
var surface := 258.0  ## a linha d'água
var mid := 539.0  ## o meio do quadro da patinha
var top := 10.0  ## onde começa o placar
var safe_bottom := 0.0
var clock := 0.0
var shake := 0.0
var reduced := false
var finger := NO_FINGER
var finger_at := Vector2.ZERO


func setup(p_game: LakeGame) -> void:
	game = p_game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	reduced = Motion.reduced
	fx.reduced = reduced
	pup.reduced = reduced
	bench = LakeBench.new(self)
	lagoon = LakeLagoon.new(self)
	fight = LakeFight.new(self)
	pup.reset("holder", "wag")


## Mudou o tamanho da tela (`height_u` = altura em u).
func layout(height_u: float) -> void:
	height = height_u
	size = Vector2(360.0, height)
	safe_bottom = SAFE_BOTTOM if height >= 700.0 else 0.0
	surface = clampf(minf(height * 0.3 + 24.0, height * 0.42 - 72.0), 220.0, 322.0)
	mid = height - FRAME_UP - safe_bottom
	pup.place(surface, 0.0)
	fx.paw_spot = Vector2(332.0, top + 24.0)
	fx.coin_spot = Vector2(318.0, top + 64.0)
	queue_redraw()


## Uma pescaria nova: a linha sobe seca, com a isca pendurada.
func start(p_run: LakeFishing.Run) -> void:
	run = p_run
	mode = "lake"
	shake = 0.0
	drop_finger()
	fx.clear()
	lagoon.begin()
	queue_redraw()


## Fisgou: a briga começa na mesma cena. `from`: {x, y, size, perfect, clean} de onde o peixe está; {} = briga direta (teste).
func start_fight(from: Dictionary = {}) -> void:
	mode = "fight"
	fight.begin(from)
	queue_redraw()


## Um passo do motor (o robô dos testes age antes dele).
func step() -> void:
	if game.robot.is_valid():
		game.robot.call(run)
	run.step()


func update(delta: float) -> void:
	if run == null:
		return
	clock += delta
	fx.clock = clock
	shake = maxf(0.0, shake - delta)
	if mode == "lake":
		lagoon.update(delta)
	else:
		fight.update(delta)
	fx.update(delta)
	queue_redraw()


func _draw() -> void:
	pen.begin(self)
	if run == null:
		return
	if shake > 0.0 and not reduced:
		var a := minf(5.0, shake * 16.0)
		pen.move(sin(clock * 83.0) * a, cos(clock * 71.0) * a * 0.7)
	if mode == "lake":
		lagoon.draw(pen)
	else:
		fight.draw(pen)


# --- O dedo (em u) --------------------------------------------------------------------------------------------------

func finger_down(id: int, at: Vector2) -> void:
	if run == null or mode == "over":
		return
	if mode == "fight" and fight.tap_dog(at):
		return
	var first := finger == NO_FINGER
	if first:
		finger = id
		finger_at = at
	if mode == "lake":
		lagoon.down(at, first)
	else:
		fight.down(at, first)


func finger_move(id: int, at: Vector2) -> void:
	if id != finger or run == null:
		return
	var by := at - finger_at
	finger_at = at
	if mode == "lake":
		lagoon.move(by)
	elif mode == "fight":
		fight.move(at)


func finger_up(id: int) -> void:
	if id != finger:
		return
	finger = NO_FINGER
	if mode == "lake":
		lagoon.up()
	elif mode == "fight":
		fight.up()


func drop_finger() -> void:
	if finger != NO_FINGER:
		finger_up(finger)


func holding() -> bool:
	return finger != NO_FINGER


# --- O que a pessoa já aprendeu (some a mãozinha da primeira vez) ---------------------------------------------------

func knows(key: String) -> bool:
	return game.trial == "" and bool(GameState.lake_lesson(key)) or game.trial != "" and game.trial_lessons.has(key)


func count(key: String) -> int:
	return int(game.trial_lessons.get(key, 0)) if game.trial != "" else int(GameState.lake_lesson(key, 0))


func learn(key: String, value: Variant = true) -> void:
	if game.trial != "":
		game.trial_lessons[key] = value
	else:
		GameState.learn_lake(key, value)
