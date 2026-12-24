class_name PetBackdrop
extends Control
## Fundo da tela do Tiro: o quarto ilustrado (`home_room.png`) cobrindo a tela inteira (corte centralizado, sem
## esticar). O Tiro continua em pixel por cima; `pet_feet()` é o ponto onde as patinhas pisam no chão do quarto.
## O quadro 336×284 vira 512×432 (`ZOOM`); `pet_feet().y` fica 19 px acima das patas reais porque o código assume 0,81
## da altura do quadro.

const ZOOM := 1.5238
## Onde `pet_feet` fica, contado do pé da tela: as patinhas pisam 19 px abaixo (a 182 do fim).
const FEET_ABOVE_BOTTOM := 201.0
var texture: Texture2D = preload("res://assets/sprites/ui/home/home_room.png")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(queue_redraw)
	queue_redraw()


## A barra de abas cresce com a largura da tela (104 px em 360): tudo o que fica sobre ela sobe junto.
static func tab_extra(width: float) -> float:
	return maxf(0.0, roundf(width * 311.0 / 1080.0) - 104.0)


func pet_feet() -> Vector2:
	return Vector2(size.x * 0.5, size.y - FEET_ABOVE_BOTTOM - tab_extra(size.x))


## Retângulo do quarto na tela (a imagem cobre `size`; o que passa das bordas é cortado).
func scene_rect() -> Rect2:
	var image := texture.get_size()
	var factor := maxf(size.x / image.x, size.y / image.y)
	var shown := image * factor
	return Rect2((size - shown) / 2.0, shown)


func _draw() -> void:
	draw_texture_rect(texture, scene_rect(), false)
