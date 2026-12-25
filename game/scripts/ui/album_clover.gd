class_name AlbumClover
extends Control
## O trevo da Sorte do Álbum: quatro folhas que acendem uma por uma. Cada folha acesa vale uma estrela.

const RATIO := 1.088  ## altura / largura do desenho
const HEART := Vector2(0.4928, 0.4376)  ## onde as folhas se encontram (fração do desenho)
const LEAVES := [Vector2(0.26, 0.24), Vector2(0.735, 0.24), Vector2(0.735, 0.625), Vector2(0.26, 0.625)]
const STAR := 0.31  ## lado da estrela, em fração da largura
const LAP := 0.002  ## as folhas se sobrepõem um fio para não aparecer emenda

## 1 = acesa, 0 = apagada.
var lit: Array[float] = [1.0, 1.0, 1.0, 1.0]
## Quanto cada folha está saltada (0 = no lugar).
var puff: Array[float] = [0.0, 0.0, 0.0, 0.0]
## Tamanho da estrela de cada folha (0 = sem estrela).
var stars: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _on := AlbumPage.art("clover")
var _off := AlbumPage.art("clover_off")
var _star := AlbumPage.art("star")


func _init(wide: float) -> void:
	name = "Clover"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size = Vector2(wide, wide * RATIO)
	pivot_offset = size * HEART


## Apaga as quatro (o sorteio vai começar).
func dim() -> void:
	lit.fill(0.0)
	stars.fill(0.0)
	queue_redraw()


func light(index: int, on: bool) -> void:
	lit[index] = 1.0 if on else 0.0
	queue_redraw()


## O meio da folha, na tela.
func leaf(index: int) -> Vector2:
	return get_global_transform() * (size * LEAVES[index])


func star_side() -> float:
	return size.x * STAR


func _draw() -> void:
	var heart := size * HEART
	for i in 4:
		var x := 0.0 if i in [0, 3] else HEART.x - LAP
		var y := 0.0 if i < 2 else HEART.y - LAP
		var end := Vector2(HEART.x + LAP if x == 0.0 else 1.0, HEART.y + LAP if y == 0.0 else 1.0)
		var part := Rect2(Vector2(x, y), end - Vector2(x, y))
		var texture := _on if lit[i] > 0.5 else _off
		draw_set_transform(heart, 0.0, Vector2.ONE * (1.0 + puff[i]))
		draw_texture_rect_region(texture, Rect2(part.position * size - heart, part.size * size), Rect2(part.position * texture.get_size(), part.size * texture.get_size()))
	draw_set_transform(Vector2.ZERO)
	for i in 4:
		if stars[i] <= 0.0: continue
		var side := star_side() * stars[i]
		draw_texture_rect(_star, Rect2(size * LEAVES[i] - Vector2(side, side * 0.95) / 2.0, Vector2(side, side * 0.95)), false)
