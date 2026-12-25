class_name LakeDemos
extends RefCounted
## O que cada ajuda faz, em desenho animado e sem texto: primeiro sem ela dá errado, ela cai na cena, e com ela dá certo.
## Só desenha; o motor não entra aqui. Porte de `tools/lab_briga/demos.js`.

const LONG := 3.8


## Desenha a cena da ajuda `id` num quadrinho de (0, 0) a (wide, tall) u do que está valendo no pincel, no instante `clock`.
## `calm`: só a parte que dá certo, parada (Menos animação).
static func draw(_pen: LakePen, _id: String, _clock: float, _wide: float, _tall: float, _calm := false) -> void:
	pass
