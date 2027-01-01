class_name GuideHand
extends TextureRect
## A mãozinha do guia: demonstra em laço o gesto que a pessoa deve fazer (tocar, arrastar, esfregar, fazer carinho).
## Some no primeiro toque e volta 2,4 s depois de soltar, se a lição ainda estiver na tela. Tempos e quadros são os do
## protótipo aprovado (`docs/plans/home/prototipo/app.js`, `drawHand`).
## Pode ser chamada a cada quadro: repetir o mesmo gesto só atualiza os pontos. Os pontos podem ser `Vector2` ou `Callable`.

const SIZE := Vector2(46.0, 82.0)
const TIP := Vector2(27.0, 3.0)  ## a ponta do dedo dentro do desenho
const LATE := 0.65  ## espera depois que o passo começa
const BACK := 2.4  ## espera depois que a pessoa solta o dedo
const ROOM := 62.0  ## altura que a mão precisa abaixo do ponto; sem ela (abas), a mão vem de cima, apontando para baixo

## Quadros de cada gesto: duração, momentos, deslocamento (x, y), escala e transparência.
const TAP := [1.5, [0.0, 0.2, 0.42, 0.62, 0.9, 1.0],
	[Vector2(10, 22), Vector2(8, 16), Vector2.ZERO, Vector2(8, 16), Vector2(8, 16), Vector2(10, 22)],
	[1.0, 1.0, 0.88, 1.0, 1.0, 1.0], [0.0, 1.0, 1.0, 1.0, 1.0, 0.0]]
const PAT_TIME := 2.3
const PAT_AT := [0.0, 0.12, 0.34, 0.56, 0.8, 1.0]
const RUB_TIME := 3.0
const RUB_AT := [0.0, 0.14, 0.36, 0.5, 0.64, 0.78, 1.0]
const DRAG_TIME := 2.1
const DRAG_AT := [0.0, 0.14, 0.66, 0.8, 1.0]

const GROUP := &"guide_hands"

var kind := ""  ## "", "tap", "drag", "rub" ou "pat"
var _from: Variant = Vector2.ZERO
var _to: Variant = Vector2.ZERO
var _width := 52.0
var _wait := 0.0
var _clock := 0.0
var _held := false
var _lean := 0.0  ## "tap": inclinação da mão (radianos), para ela entrar pelo lado e não tapar o que está embaixo


func _init() -> void:
	name = "TutorialHand"
	add_to_group(GROUP)
	texture = preload("res://assets/sprites/ui/cook_together/hand.png")
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = TIP
	hide()


## Tocar em `at`.
func tap(at: Variant, late: float = LATE, lean := 0.0) -> void:
	_lean = lean
	_start("tap", at, at, late)


## Arrastar de `from` até `to`.
func drag(from: Variant, to: Variant, late: float = LATE) -> void:
	_start("drag", from, to, late)


## Pegar em `from` e esfregar em volta de `at`.
func rub(from: Variant, at: Variant, late: float = LATE) -> void:
	_start("rub", from, at, late)


## Carinho: vai e vem `width` para cada lado de `at`.
func pat(at: Variant, width: float = 52.0, late: float = LATE) -> void:
	_width = width
	_start("pat", at, at, late)


## Alguma mãozinha está à vista agora?
static func pointing(tree: SceneTree) -> bool:
	return tree.get_nodes_in_group(GROUP).any(func(hand: Node) -> bool: return (hand as GuideHand).is_visible_in_tree())


## Nada para mostrar.
func rest() -> void:
	kind = ""
	hide()


## O mesmo gesto num passo novo: começa de novo, com a espera.
func restart(late: float = LATE) -> void:
	_wait = late
	_clock = 0.0
	hide()


var _late := LATE
var _old_touch := false  ## o dedo já estava na tela quando este passo começou


func _start(next: String, from: Variant, to: Variant, late: float) -> void:
	_from = from
	_to = to
	if next == kind:
		return
	kind = next
	_late = late
	_old_touch = _held
	restart(late)


func _input(event: InputEvent) -> void:
	var down := false
	if event is InputEventScreenTouch:
		down = event.pressed
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		down = event.pressed
	else:
		return
	_held = down
	if kind == "":
		return
	# Soltar o toque que só passou a fala anterior não é tentativa: a mão vem na hora combinada, sem a espera longa.
	restart(_late if _old_touch and not down else BACK)
	_old_touch = false


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_held = false


func _process(delta: float) -> void:
	if kind == "" or _held:
		if visible: hide()
		return
	if _wait > 0.0:
		_wait -= delta
		return
	var from := _point(_from)
	var to := _point(_to)
	if not from.is_finite() or not to.is_finite():
		if visible: hide()
		return
	rotation = (_lean if _lean != 0.0 else (PI if from.y + ROOM > get_viewport_rect().size.y else 0.0)) if kind == "tap" else 0.0
	if Motion.reduced:
		_pose(from, 1.0, 1.0)
	else:
		_clock += delta
		_draw_gesture(from, to)
	if not visible: show()


static func _point(value: Variant) -> Vector2:
	return (value as Callable).call() if value is Callable else value


func _draw_gesture(from: Vector2, to: Vector2) -> void:
	match kind:
		"tap":
			var p := _phase(float(TAP[0]))
			var way: Vector2 = HomeAnim.keys(TAP[1], TAP[2], p)
			_pose(from + way.rotated(rotation), HomeAnim.keys(TAP[1], TAP[3], p), HomeAnim.keys(TAP[1], TAP[4], p))
		"pat":
			var p := _phase(PAT_TIME)
			var d := _width
			var way: Vector2 = HomeAnim.keys(PAT_AT, [Vector2(-d, 0), Vector2(-d, 0), Vector2(d, 5), Vector2(-d, 2), Vector2(d, 5), Vector2(d, 8)], p)
			_pose(from + way, HomeAnim.keys(PAT_AT, [1.0, 0.92, 0.92, 0.92, 0.92, 1.0], p), HomeAnim.keys(PAT_AT, [0.0, 1.0, 1.0, 1.0, 1.0, 0.0], p))
		"rub":
			var p := _phase(RUB_TIME)
			var at: Vector2 = HomeAnim.keys(RUB_AT, [from, from, to + Vector2(-46, -30), to + Vector2(46, -12), to + Vector2(-46, 14), to + Vector2(46, 34), to + Vector2(0, 40)], p)
			_pose(at, HomeAnim.keys(RUB_AT, [1.0, 0.9, 0.9, 0.9, 0.9, 0.9, 1.0], p), HomeAnim.keys(RUB_AT, [0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.0], p))
		"drag":
			var p := _phase(DRAG_TIME)
			_pose(HomeAnim.keys(DRAG_AT, [from, from, to, to, to], p), HomeAnim.keys(DRAG_AT, [1.0, 0.9, 0.9, 1.05, 1.05], p), HomeAnim.keys(DRAG_AT, [0.0, 1.0, 1.0, 1.0, 0.0], p))


## Onde o laço está, de 0 a 1, já com a curva do protótipo (vale para a volta inteira).
func _phase(seconds: float) -> float:
	return HomeAnim.bezier(HomeAnim.EASE_IN_OUT, fposmod(_clock, seconds) / seconds)


func _pose(tip: Vector2, zoom: float, alpha: float) -> void:
	position = tip - TIP
	scale = Vector2.ONE * zoom
	modulate.a = alpha
