class_name LakeFight
extends RefCounted
## A briga: argola na patinha. Porte da parte da briga de `tools/lab_briga/tela.js`.

var scene: LakeScene
var word := ""
var freeze := ""  ## "toque" | "solte": a primeira vez congela


func _init(p_scene: LakeScene) -> void:
	scene = p_scene


func begin(_from: Dictionary) -> void:
	pass


func update(_delta: float) -> void:
	pass


func draw(pen: LakePen) -> void:
	pen.shore(scene.surface)
	pen.fight_water("raso", scene.surface, scene.height)
	pen.jetty(scene.surface)
	scene.pup.draw(pen)


func down(_at: Vector2, _first: bool) -> void:
	pass


func move(_at: Vector2) -> void:
	pass


func up() -> void:
	pass


## Com a patinha do Tiro cheia, tocar nele (ou nela) chama a força. Verdadeiro se o toque era isso.
func tap_dog(_at: Vector2) -> bool:
	return false
