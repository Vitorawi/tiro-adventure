class_name DevSkip
extends Control
## Atalho da versão de testes: "Pular" com 1, 2 ou 3 estrelas. Aparece no caminho do quintal, no mapa da lagoa e na caixa do
## Feirante; quem dá as estrelas é o `GameState.dev_*`. No jogo publicado não existe. Nós: `DevSkip`, `Skip_1..3`.

const TALL := 38.0
const WIDE := 52.0


## Põe o atalho em `host` (nada fora da versão DEV). `action` recebe 1, 2 ou 3; `short` = sem a palavra, para canto apertado.
static func put(host: Control, action: Callable, at: Vector2 = Vector2(8, 8), short: bool = false) -> DevSkip:
	if not BuildInfo.is_dev():
		return null
	var row := DevSkip.new()
	row.name = "DevSkip"
	row.position = at
	var start := 2.0 if short else 54.0
	var wide := 48.0 if short else WIDE
	row.size = Vector2(start + wide * 3.0, TALL)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(row)
	HomeUi.patch(row, Rect2(0, 0, row.size.x, TALL), Palette.ALERT, 19)
	if not short:
		HomeUi.text(row, "Pular", Rect2(6, 0, 50, TALL), 15, Color.WHITE)
	for stars in range(1, 4):
		var button := BagUi.plain_button(action.bind(stars))
		button.mouse_filter = Control.MOUSE_FILTER_STOP  # o toque não passa para a tela de trás
		button.name = "Skip_%d" % stars
		button.position = Vector2(start + (stars - 1) * wide, 0)
		button.size = Vector2(wide, TALL)
		row.add_child(button)
		var pill := HomeUi.patch(button, Rect2(2, 4, wide - 6.0, TALL - 8.0), Color("fff6df"), 15)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		HomeUi.text(button, str(stars), Rect2(6, 4, 16, TALL - 8.0), 16)
		var star := TextureRect.new()
		star.texture = QuestArt.icon("xp")
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		star.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star.position = Vector2(21, 9)
		star.size = Vector2(20, 20)
		button.add_child(star)
	return row


## O ponto da tela está no atalho? (telas que leem o dedo direto)
func holds(point: Vector2) -> bool:
	return is_visible_in_tree() and get_global_rect().has_point(point)
