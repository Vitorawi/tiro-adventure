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
const OVERHANG := 46.0      # quanto a pessoa pode passar do topo da caixa


static func of(size: Vector2) -> Dictionary:
	var x0 := roundf((size.x - WIDTH) / 2.0)
	var up := PetBackdrop.tab_extra(size.x)
	var bottom := size.y - up
	var ptop := bottom - BALLOON_UP
	var hp := minf(PERSON_MAX, ptop - PERSON_HEAD)
	return {
		"x0": x0, "up": up, "ptop": ptop, "hp": hp,
		"road": Rect2(ROAD.position + Vector2(x0, 0.0), ROAD.size),
		"person_box": Rect2(x0, ptop + SEAT - hp - OVERHANG, WIDTH, hp + OVERHANG),
		"balloon": Vector2(x0 + BALLOON_X, ptop),
		"faces_y": bottom - FACES_UP,
		"tiro_feet": bottom - TIRO_UP,
	}
