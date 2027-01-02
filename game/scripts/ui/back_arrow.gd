class_name BackArrow
extends RefCounted
## A seta de voltar do jogo, uma só: quem está UM NÍVEL DENTRO de uma tela (a foto grande do Álbum, as Habilidades da
## cozinha, o peixe do almanaque, o galinheiro) volta por ela, sempre no canto de cima à esquerda. Não é o jeito de sair da tela: tela
## cheia sai pelo "Sair" da barra de baixo (`ScreenBar`) e pop-up fecha no X (`PopBox`).
## Passar de uma página para a outra é outro desenho: a setinha sem haste (`cv_arrow`).
## Ver docs/plans/padrao_telas/README.md.

const SIZE := 48.0
const DISC := 42.0
const AT := Vector2(6, 8)  # canto de cima à esquerda, em 360 de largura


static func make(host: Node, node_name: String, act: Callable, at: Vector2 = AT) -> Button:
	var button := Button.new()
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.position = at
	button.size = Vector2(SIZE, SIZE)
	button.pivot_offset = button.size / 2.0
	host.add_child(button)
	art(button)
	button.pressed.connect(act)
	Motion.press(button)
	return button


## Só o desenho, no meio de um botão que já existe.
static func art(button: Control) -> TextureRect:
	var edge := (button.size - Vector2(DISC, DISC)) / 2.0
	return SeedBox.pic(button, SeedBox.art("back"), Rect2(edge, Vector2(DISC, DISC)), "Arrow")
