class_name LakeHud
extends Control
## O que fica por cima da cena: sair, nível, almanaque, desafio do dia e a etiqueta dos raros. Nó em u.
## Nós (testes): `LakeExit`, `LakeBook`.

var game: LakeGame


func setup(p_game: LakeGame) -> void:
	game = p_game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func layout(height_u: float) -> void:
	size = Vector2(360.0, height_u)


func refresh() -> void:
	queue_redraw()


func tick(_delta: float) -> void:
	pass


## O toque em `at` (u) é de um botão daqui?
func blocks(_at: Vector2) -> bool:
	return false
