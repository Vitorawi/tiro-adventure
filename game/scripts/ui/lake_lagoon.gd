class_name LakeLagoon
extends RefCounted
## A lagoa viva: descer a isca, passear, chamar o peixe seguindo a patinha dourada e tocar no azul. Porte de
## `tools/lab_briga/lagoa.js` (desenho em `docs/plans/pesca_v2/09_LAGOA_VIVA.md`).

var scene: LakeScene
var word := ""
var freeze := ""  ## "toque" | "solte": a primeira vez congela


func _init(p_scene: LakeScene) -> void:
	scene = p_scene


func begin() -> void:
	pass


func update(_delta: float) -> void:
	pass


func draw(pen: LakePen) -> void:
	pen.water(scene.surface, scene.height)
	pen.shore(scene.surface)
	pen.jetty(scene.surface)
	scene.pup.draw(pen)


func down(_at: Vector2, _first: bool) -> void:
	pass


func move(_by: Vector2) -> void:
	pass


func up() -> void:
	pass


## A isca ou a ajuda mudou: ela voa de `from` (u) até a linha.
func gear_changed(_kind: String, _from: Vector2) -> void:
	pass
