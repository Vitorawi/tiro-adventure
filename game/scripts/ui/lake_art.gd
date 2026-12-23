class_name LakeArt
extends RefCounted
## Arte da lagoa (pesca v2): texturas de `ui/lake/`, medidas e âncoras de `data/lake_art.json`. 3 px = 1 u.
## Não depende de autoload.

const DIR := "res://assets/sprites/ui/lake/"
const META := "res://data/lake_art.json"
const PX := 3.0  ## pixels da peça por unidade de tela (360 u de largura)

static var _meta: Dictionary = {}
static var _tex: Dictionary = {}
static var _swim: Shader


static func meta(id: String) -> Dictionary:
	if _meta.is_empty():
		_meta = JSON.parse_string(FileAccess.get_file_as_string(META)) as Dictionary
	return _meta.get(id, {})


static func has(id: String) -> bool:
	return not meta(id).is_empty()


static func tex(id: String) -> Texture2D:
	if not _tex.has(id):
		var path := DIR + id + ".png"
		if not ResourceLoader.exists(path):
			path = DIR + id + ".webp"
		_tex[id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex[id]


## Tamanho da peça em unidades de tela.
static func size(id: String) -> Vector2:
	var s: Array = meta(id).get("size", [0, 0])
	return Vector2(float(s[0]), float(s[1])) / PX


## Âncora em unidades de tela, a partir do canto de cima à esquerda da peça.
static func anchor(id: String, key: String, fallback := Vector2.ZERO) -> Vector2:
	var a: Variant = meta(id).get(key)
	if a is Array and (a as Array).size() >= 2:
		return Vector2(float(a[0]), float(a[1])) / PX
	return fallback


static func swim_shader() -> Shader:
	if _swim == null:
		_swim = load("res://assets/shaders/lake_swim.gdshader") as Shader
	return _swim


## Nome da peça de arte de um peixe ("fish_carp" ou "legend_vovo"), calmo ou fazendo força.
static func fish_piece(id: String, pull := false) -> String:
	var base := id if has(id) else "fish_" + id
	return base + "_pull" if pull and has(base + "_pull") else base


## Solta as texturas (ao sair da lagoa: a memória do celular é pouca).
static func release() -> void:
	_tex.clear()
