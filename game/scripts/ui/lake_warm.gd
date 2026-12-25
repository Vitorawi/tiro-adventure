class_name LakeWarm
extends Control
## A cortina da entrada: um peixinho nada e as bolhas sobem enquanto, em quadros curtos, as figuras são carregadas e as
## letras grandes criadas, para nada engasgar no meio da pescaria. Avisa `done` quando a lagoa pode aparecer.

signal done

const BUDGET := 18000  ## µs de carga por quadro
const LETTERS := "SigauptnheroltNãqTád0123456789PfFçRcLsDémxGjvbBEA?! "
const AT_ONCE := 14  ## letras por quadro
const FISH := "fish_lambari"
const BUBBLES := 9

var _pen := LakePen.new()
var _now := ""  ## as letras deste quadro
var _next := 0
var _t := 0.0
var _sent := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(delta: float) -> void:
	if not Motion.reduced:
		_t += minf(delta, 0.05)
	queue_redraw()
	if _sent or not LakeArt.load_some(BUDGET):
		return
	if _next < LETTERS.length():
		_now = LETTERS.substr(_next, AT_ONCE)
		_next += AT_ONCE
		return
	_sent = true
	done.emit()


func _draw() -> void:
	_pen.begin(self)
	for letter in _now:
		_pen.warm(letter, Vector2(-400.0, -400.0))  # fora da tela: só para a letra ficar pronta
	_now = ""
	var mid := size * 0.5
	for i in BUBBLES:
		var k := fposmod(_t * (0.4 + 0.12 * (i % 3)) + i * 0.37, 1.0)
		var x := mid.x + (fposmod(i * 0.618, 1.0) - 0.5) * 190.0 + sin(_t * 2.0 + i) * 6.0
		_pen.disc(x, mid.y + 110.0 - k * 260.0, 3.0 + i % 4 * 1.8, Color(1, 1, 1, 0.32 * sin(PI * k)))
	_pen.piece(FISH, mid.x + sin(_t * 1.6) * 14.0, mid.y + sin(_t * 2.3) * 5.0, 104.0, 1.0, 1.0 + 0.04 * sin(_t * 9.0), 1.0, 0.07 * sin(_t * 4.5))
