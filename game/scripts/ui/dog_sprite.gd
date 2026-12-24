extends TextureRect
## O quadro do Tiro é bem maior que o desenho dele e passa por cima das coisas do quarto (o
## comedouro): o toque que cai nelas fica com elas, mesmo ele sendo desenhado na frente.

var blockers: Array[Control] = []


func _has_point(point: Vector2) -> bool:
	var at := get_global_transform() * point
	for blocker: Control in blockers:
		if blocker.is_visible_in_tree() and blocker.get_global_rect().has_point(at):
			return false
	return Rect2(Vector2.ZERO, size).has_point(point)
