class_name WorldTransition
extends CanvasLayer
## A viagem de um lugar a outro sem passar pelo mapa: nuvens entram dos dois lados, cobrem a troca e vão embora.
## A cobertura usa o canvas do mundo (z 5), preservando o HUD (z 8) e as abas acima dela.

const COVER_TIME := 0.34

var busy: bool = false
var _cover: Cover
var _tween: Tween


func _ready() -> void:
	_cover = Cover.new()
	_cover.name = "CloudCover"
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	_cover.clip_contents = true
	_cover.z_index = 5
	(get_parent() as Control).add_child.call_deferred(_cover)
	_cover.hide()


func travel(change_world: Callable) -> void:
	busy = true
	_cover.show()
	_tween = create_tween()
	_tween.tween_method(_cover.set_amount, 0.0, 1.0, COVER_TIME)
	await _tween.finished
	change_world.call()
	await get_tree().process_frame  # a sala nova já aparece montada quando as nuvens abrem
	_tween = create_tween()
	_tween.tween_method(_cover.set_amount, 1.0, 0.0, COVER_TIME * 1.15)
	await _tween.finished
	_cover.hide()
	busy = false


class Cover extends Control:
	const ROW := 74.0
	const PUFF := 250.0
	const FILL := Color("fdf7f3")

	var _amount := 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func set_amount(value: float) -> void:
		_amount = value
		queue_redraw()

	func _draw() -> void:
		var middle := size.x / 2.0
		var rows := ceili(size.y / ROW) + 2
		var e := MapArt.travel(_amount)
		for side: float in [-1.0, 1.0]:
			var edge := middle + side * lerpf(middle + PUFF * 0.6, -6.0, e)
			draw_rect(Rect2(minf(edge, middle + side * (middle + 4.0)), 0.0, absf(middle + side * (middle + 4.0) - edge), size.y) \
					if (edge - middle) * side < middle else Rect2(), FILL)
			for i in rows:
				var at := Vector2(edge + side * (18.0 + 26.0 * MapArt.seeded(i + side * 5.0)), (i - 0.4) * ROW)
				MapArt.stamp(self, "nuvem_%d" % int(MapArt.seeded(i * 3.0 + side) * 5.0), at, PUFF * (0.85 + 0.3 * MapArt.seeded(i + 40.0 + side)))
