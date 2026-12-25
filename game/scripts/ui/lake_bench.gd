class_name LakeBench
extends RefCounted
## A caixa de pesca, embaixo da lagoa: três iscas e uma ajuda. A escolhida abre e mostra, na água da fundura dela, quem vem
## comer. Só desenho e toque: quem troca é o `LakeGame`. Porte de `tools/lab_briga/banca.js`.

const TALL := 127.0

var scene: LakeScene


func _init(p_scene: LakeScene) -> void:
	scene = p_scene


func reset() -> void:
	pass


func update(_delta: float) -> void:
	pass


func top() -> float:
	return scene.height - scene.safe_bottom - 5.0 - TALL


## O que está embaixo do dedo: id da isca, "help" ou "".
func at(_point: Vector2) -> String:
	return ""


func draw(_pen: LakePen, _drop: float, _gone := "") -> void:
	pass
