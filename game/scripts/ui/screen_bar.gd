class_name ScreenBar
extends RefCounted
## A barra de baixo de TODA tela cheia: a mesma tábua, os mesmos encaixes redondos e as mesmas pílulas com o nome da
## barra do jogo (`NavTab`). Até quatro botões saem do tamanho dos da barra do jogo; com cinco ou mais eles diminuem
## juntos. "Sair" é sempre o último, à direita. Medidas em 360 de largura.
## Uso: `art(barra)` uma vez, `tab(botão, nome, ícone)` em cada botão e `place(...)` ao medir a tela.
## Ver docs/plans/padrao_telas/README.md.

const WIDE := 360.0
const TALL := 104.0  # altura da tábua em 360 de largura (a da barra do jogo)
const WIDEST := 460.0  # em tela larga (computador, tablet) os botões não se espalham mais do que isto, e a tábua não fica mais alta
const SIDE := 11.0   # margem dos lados, igual à da barra do jogo
const STEP := 112.0  # com poucos botões eles não se afastam mais do que isto
const OUT := "res://assets/sprites/ui/kitchen/tab_out.png"


## A tábua, atrás dos botões.
static func art(bar: Control) -> TextureRect:
	var board := SeedBox.pic(bar, HomeUi.tex("tabbar"), Rect2(0, 0, WIDE, TALL), "Board")
	board.stretch_mode = TextureRect.STRETCH_SCALE
	return board


static func tall(wide: float) -> float:
	return roundf(minf(wide, 372.0) * 311.0 / 1080.0)


## O rosto de um botão da barra.
static func tab(button: Button, title: String, icon: Texture2D) -> ScreenTab:
	var face := ScreenTab.new()
	button.add_child(face)
	face.build(button, title, icon)
	return face


## Espalha os botões no meio de `wide` a partir de `left`, todos do mesmo tamanho.
static func place(tabs: Array, wide: float = WIDE, left: float = 0.0) -> void:
	var count := tabs.size()
	if count == 0:
		return
	var step := minf(STEP, (minf(wide, WIDEST) - SIDE * 2.0) / count)
	for i in count:
		var face := tabs[i] as ScreenTab
		face.button.size = Vector2(minf(step, 96.0), TALL - 4.0)
		face.button.pivot_offset = face.button.size / 2.0
		face.button.position = Vector2(left + wide / 2.0 + (i - (count - 1) / 2.0) * step - face.button.size.x / 2.0, 0)
		face.fit(step)
