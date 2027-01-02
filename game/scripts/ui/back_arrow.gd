class_name BackArrow
extends RefCounted
## A seta de voltar do jogo, uma só, sempre no canto de cima à esquerda. Serve para quem está um nível dentro de uma tela (a
## foto grande do Álbum, as Habilidades da cozinha, o galinheiro) e para sair das telas que deixam o menu do jogo embaixo
## (Álbum, Almanaque, lagoa, Crescimento, Dia e noite). Tela com barra própria sai pelo "Sair" (`ScreenBar`); pop-up fecha no X.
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


## O outro canto do alto: o que a tela tem a mais (Caderneta, Ajuda, Almanaque), um disco com o nome embaixo. `center` é o
## meio do disco; sem ele, o canto da direita.
static func corner(host: Control, node_name: String, icon: Texture2D, caption: String, act: Callable, center: Vector2 = Vector2.ZERO) -> Button:
	var button := Button.new()
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.size = Vector2(72, 66)
	button.position = (center if center != Vector2.ZERO else Vector2(host.size.x - 36.0, 30.0)) - Vector2(36, 24)
	button.pivot_offset = Vector2(36, 24)
	host.add_child(button)
	SeedBox.pic(button, HomeUi.tex_plain("map_disc"), Rect2(12, 0, 48, 48), "Disc")
	SeedBox.pic(button, icon, Rect2(20, 8, 32, 32), "Art")
	HomeUi.text(button, caption, Rect2(-2, 47, 76, 18), 12, Color.WHITE, Palette.WOOD_INK, 4, "Caption")
	button.pressed.connect(act)
	Motion.press(button)
	return button
