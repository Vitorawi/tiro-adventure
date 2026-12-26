class_name NotebookBalloon
extends Control
## A fala do Tiro, à direita dele. Uma por vez: salta, fica o tempo de ler e some sozinha.

signal gone

const TALL := 42.0

var label: Label
var room := 200.0  # largura que ele pode ocupar
var _anim := HomeAnim.new()
var _on := false


func _init() -> void:
	name = "Speech"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	label = HomeUi.text(self, "", Rect2(), 15, NotebookKit.INK, NotebookKit.INK, 0, "SpeechText")
	hide()
	add_child(_anim)


func say(words: String, ms: float = 2600.0) -> void:
	if words == "":
		return
	var fit := HomeText.fit(label, words, room - 26.0, [15, 14, 13] as Array[int], 2)
	var lines := int(fit.lines)
	size = Vector2(minf(room, float(fit.width) + 28.0), TALL if lines < 2 else TALL + 13.0)
	label.position = Vector2(13, 0)
	label.size = Vector2(size.x - 26.0, size.y - 1.0)
	pivot_offset = Vector2(0, size.y * 0.7)
	queue_redraw()
	var big := not _on
	_on = true
	show()
	modulate.a = 1.0
	_anim.run("pop", 340 if big else 220, func(p: float) -> void: scale = Vector2.ONE * lerpf(0.2 if big else 0.94, 1.0, p), NotebookKit.SPRING)
	_anim.stop("leave")
	if Motion.reduced:
		return
	_anim.run("stay", ms, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0, hush)


func hush() -> void:
	_anim.stop("stay")
	if not _on:
		return
	_on = false
	_anim.run("leave", 180, func(p: float) -> void:
		scale = Vector2.ONE * lerpf(1.0, 0.6, p)
		modulate.a = 1.0 - p, HomeAnim.EASE_IN, 0, func() -> void:
			if not _on:
				hide()
				gone.emit())


func speaking() -> bool:
	return _on


func _draw() -> void:
	var paper := SeedBox._pill(Color8(255, 249, 234), 17, NotebookKit.WOOD, 3)
	paper.shadow_color = Color8(60, 25, 8, 80)
	paper.shadow_size = 4
	paper.shadow_offset = Vector2(0, 3)
	draw_style_box(paper, Rect2(Vector2.ZERO, size))
	var y := size.y * 0.62
	var tail := PackedVector2Array([Vector2(3, y - 8.0), Vector2(-10, y + 5.0), Vector2(3, y + 8.0)])
	draw_colored_polygon(tail, Color8(255, 249, 234))
	draw_polyline(tail, NotebookKit.WOOD, 2.6, true)
