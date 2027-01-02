class_name NotebookTrick
extends Control
## O Tiro fazendo um truque na folha. O que ele ainda não sabe fica a lápis, parado na pose.

const REST := "sit_7"
const STILL := {"talk": 3, "roll": 4, "jump": 3, "spin": 3}   # os que terminam sentados mostram o meio
const LOOP := 2.2

var id := "sit"
var known := true
var _poses := DogPoses.new("play")
var _dog: InkPic
var _feet := Vector2.ZERO
var _tall := 100.0
var _steps: Array[Vector2] = []  # quadro, segundos
var _left := 0.0
var _clock := 0.0
var _playing := ""


func _init(host: Node, trick: String, knows: bool, feet: Vector2, height: float) -> void:
	name = "TrickDog"
	id = trick
	known = knows
	_feet = feet
	_tall = height
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(self)
	var floor_shade := NotebookKit.fill(self, NotebookKit.soft_disc(), Rect2(feet.x - height * 0.34, feet.y - 9.0, height * 0.68, 16), "Shadow")
	floor_shade.modulate = Color(0.35, 0.2, 0.08, 0.4)
	_dog = InkPic.new(self, null, Rect2(), 1.0, "Dog")
	_dog.stretch_mode = TextureRect.STRETCH_SCALE
	if known:
		_frame(REST)
	else:
		_frame(still(id))
		_dog.part = 0.0


func enter() -> void:
	if known:
		perform()


func perform(trick: String = "") -> void:
	_playing = trick if trick != "" else id
	_steps.clear()
	var last := DogPoses.trick_last(_playing)
	for again in 2 if _playing in PlayActs.AGAIN else 1:
		for q in last + 1:
			_steps.append(Vector2(q, 0.1))
	if not _playing in PlayActs.AGAIN:   # segura a pose um instante
		_steps.append(Vector2(last, 0.9))
	_left = 0.0
	if Motion.reduced:
		_steps.clear()
		_frame(still(_playing))


func busy() -> bool:
	return not _steps.is_empty() or _left > 0.0


## A pose que mostra o truque parado (cartão e lápis).
static func still(trick: String) -> String:
	return DogPoses.trick(trick, int(STILL.get(trick, 7)))


func _frame(pose: String) -> void:
	_poses.put(_dog, pose, _tall / _poses.box(REST).size.y)
	_dog.pivot_offset = -_dog.position
	_dog.position += _feet


func _process(delta: float) -> void:
	if Motion.reduced or not is_visible_in_tree():
		return
	_clock += delta
	if known:
		var breath := (1.0 - cos(_clock * TAU / 2.4)) / 2.0
		_dog.scale = Vector2(1.0 + 0.012 * breath, 1.0 - 0.015 * breath)
	if not busy():
		return
	_left -= delta
	if _left > 0.0:
		return
	if _steps.is_empty():
		_left = 0.0
		_frame(REST)
		return
	var step: Vector2 = _steps.pop_front()
	_left = step.y
	_frame(DogPoses.trick(_playing, int(step.x)))


## O gesto do truque, desenhado sem parar com a mãozinha em cima.
func show_gesture(host: Node, box: Rect2, gesture: String) -> void:
	NotebookKit.panel(host, box, NotebookKit.paper(Color(0.871, 0.667, 0.392, 0.22), 13), "GesturePaper")
	var node := Gesture.new()
	node.name = "Gesture"
	node.lines = GestureTrack.symbol_lines(gesture)
	node.position = box.position
	node.size = box.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(node)


class Gesture extends Control:
	var lines: Array = []
	var _t := 0.0

	func _process(delta: float) -> void:
		if not Motion.reduced and is_visible_in_tree():
			_t = fmod(_t + delta / LOOP, 1.0)
			queue_redraw()

	func _draw() -> void:
		var half := minf(size.y * 0.42, 34.0)
		var thick := clampf(half * 0.36, 7.0, 12.0)
		var drawn: Array[PackedVector2Array] = []
		var total := 0.0
		for line: PackedVector2Array in lines:
			var points := PackedVector2Array()
			for at: Vector2 in line:
				points.append(size / 2.0 + at * half)
			for i in range(1, points.size()):
				total += points[i - 1].distance_to(points[i])
			drawn.append(points)
			NotebookTrick.stroke(self, points, Color8(227, 199, 154), thick)
		var p := 1.0 if Motion.reduced else clampf((_t - 0.15) / 0.47, 0.0, 1.0)
		p = p * p * (3.0 - 2.0 * p)
		var alpha := 1.0 if Motion.reduced else clampf(minf(_t / 0.12, (1.0 - _t) / 0.1), 0.0, 1.0)
		var left := total * p
		var tip := drawn[0][0] if not drawn.is_empty() else size / 2.0
		for points: PackedVector2Array in drawn:
			if left <= 0.0 and points != drawn[0]:
				break
			var part := PackedVector2Array([points[0]])
			tip = points[0]
			for i in range(1, points.size()):
				var long := points[i - 1].distance_to(points[i])
				if left <= 0.0:
					break
				tip = points[i - 1].lerp(points[i], minf(1.0, left / long))
				part.append(tip)
				left -= long
			NotebookTrick.stroke(self, part, Color(0.965, 0.635, 0.11, alpha), thick)
		if not Motion.reduced:
			draw_texture_rect(NotebookDemo.hand_art(), Rect2(tip - Vector2(12, 3), Vector2(24, 42)), false, Color(1, 1, 1, alpha))


static func stroke(canvas: CanvasItem, points: PackedVector2Array, color: Color, thick: float) -> void:
	if points.is_empty():
		return
	canvas.draw_circle(points[0], thick / 2.0, color, true, -1.0, true)
	if points.size() < 2:
		return
	canvas.draw_polyline(points, color, thick, true)
	canvas.draw_circle(points[points.size() - 1], thick / 2.0, color, true, -1.0, true)
