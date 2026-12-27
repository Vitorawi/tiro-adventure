class_name MissionLayout
extends RefCounted
## Contas de posição da tela de Missões, uma só para a tela e para a vitrine. Tudo numa coluna de 360 centrada,
## medido de baixo para cima (os números são os do protótipo aprovado).

const WIDTH := 360.0
const ROAD := Rect2(8.0, 86.0, 344.0, 58.0)
const BALLOON_X := 10.0
const BALLOON_UP := 380.0  # topo do balão acima do pé da tela
const FACES_UP := 178.0
const TIRO_UP := 306.0
const PERSON_MAX := 338.0
const PERSON_HEAD := 126.0  # o que fica livre acima da pessoa
const SEAT := 30.0          # quanto a pessoa desce para trás do balão
const SHELF_UP := 0.0       # pé da prateleira no topo do balão: a etiqueta e a plaquinha ficam sobre a tábua
const OVERHANG := 46.0      # quanto a pessoa pode passar do topo da caixa


## Com `shelf`, a prateleira dos pedidos fica entre a pessoa e o balão, e a pessoa encolhe para a cabeça não subir.
static func of(size: Vector2, shelf: bool = false) -> Dictionary:
	var x0 := roundf((size.x - WIDTH) / 2.0)
	var up := PetBackdrop.tab_extra(size.x)
	var bottom := size.y - up
	var ptop := bottom - BALLOON_UP
	var shelf_y := ptop - SHELF_UP - MissionShelf.SIZE.y
	var seat := shelf_y + MissionShelf.PLANK.position.y + 6.0 if shelf else ptop + SEAT
	var hp := minf(PERSON_MAX, seat - PERSON_HEAD - SEAT)
	return {
		"x0": x0, "up": up, "ptop": ptop, "hp": hp,
		"road": Rect2(ROAD.position + Vector2(x0, 0.0), ROAD.size),
		"person_box": Rect2(x0, seat - hp - OVERHANG, WIDTH, hp + OVERHANG),
		"balloon": Vector2(x0 + BALLOON_X, ptop),
		"faces_y": bottom - FACES_UP,
		"shelf": Vector2(x0, shelf_y),
		"tiro_feet": minf(bottom - TIRO_UP, seat - 4.0) if shelf else bottom - TIRO_UP,
	}
