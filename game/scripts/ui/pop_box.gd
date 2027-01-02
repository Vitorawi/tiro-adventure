class_name PopBox
extends RefCounted
## A caixa fechada de TODO pop-up do jogo: madeira arredondada em volta inteira, miolo creme e o X no canto de cima,
## metade para fora (o mesmo jeito da caixa do pomar). Sem placa, sem folhas e sem escurecer a tela.
## Quem usa: `FrameCard` (comemorações, prêmios, confirmações, compras) e `HelpUi` ("Como fazer").
## Regras em docs/plans/padrao_telas/README.md.

const EDGE := 13.0      # madeira em volta do miolo
const ROUND := 17
const WIDEST := 344.0   # a largura da caixa do pomar
const MARGIN := 8.0     # da caixa à borda da tela
const TITLE_Y := 12.0   # do miolo ao título
const TITLE_H := 30.0
const TOP := EDGE + TITLE_Y + TITLE_H + 2.0  # onde o conteúdo pode começar
const TITLE_PX := 20
const CLOSE := 48.0     # alvo do X; desenhado com 40
const WOOD := Color("6a3214")
const PAPER := Color("fff6df")


static func width(screen: float) -> float:
	return clampf(screen - 2.0 * MARGIN, 280.0, WIDEST)


## A madeira com o miolo, do tamanho do dono (acompanha quando ele muda).
static func wood(node_name: String = "Art") -> Control:
	var art := Control.new()
	art.name = node_name
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shadow := Panel.new()
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade := SeedBox._pill(WOOD, 24, WOOD, 0)
	shade.shadow_color = Color(0.2, 0.1, 0.02, 0.45)
	shade.shadow_size = 14
	shade.shadow_offset = Vector2(0, 6)
	shadow.add_theme_stylebox_override("panel", shade)
	art.add_child(shadow)
	var planks := NinePatchRect.new()
	planks.name = "Wood"
	planks.texture = SeedBox.art("box3")
	for side: String in ["left", "top", "right", "bottom"]:
		planks.set("patch_margin_" + side, 84)
	planks.scale = Vector2.ONE / 3.0
	planks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.add_child(planks)
	var paper := Panel.new()
	paper.name = "Paper"
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_theme_stylebox_override("panel", SeedBox._pill(PAPER, ROUND + 1, WOOD, 3))
	art.add_child(paper)
	var lay := func() -> void:
		shadow.position = Vector2(3, 3)
		shadow.size = art.size - Vector2(6, 6)
		planks.size = art.size * 3.0
		paper.position = Vector2.ONE * (EDGE - 1.0)
		paper.size = art.size - Vector2.ONE * 2.0 * (EDGE - 1.0)
	art.resized.connect(lay)
	return art


## O desenho do X dentro de um botão de `CLOSE` de lado.
static func close_art(button: Control) -> void:
	SeedBox.pic(button, SeedBox.art("close"), Rect2(4, 4, 40, 40), "Art")


## Onde o X fica numa caixa desta largura.
static func close_at(box_width: float) -> Vector2:
	return Vector2(box_width - 40.0, -22.0)
