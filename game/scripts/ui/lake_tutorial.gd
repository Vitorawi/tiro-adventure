class_name LakeTutorial
extends Control
## A vovó na lagoa: um balão na primeira pescaria e outro no primeiro peixe. O gesto em si quem ensina é a própria cena
## (mãozinha, congelar no vermelho e no azul). Nós (testes): `GuideBalloon`.

var game: LakeGame


func setup(p_game: LakeGame) -> void:
	game = p_game
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A pessoa encostou o dedo na cena.
func touched() -> void:
	pass


## O cartão do fim apareceu.
func card(_outcome: Dictionary) -> void:
	pass


func tick(_delta: float) -> void:
	pass
