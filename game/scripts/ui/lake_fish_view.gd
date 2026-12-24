class_name LakeFishView
extends Node2D
## Um peixe que nada: a origem do nó é o centro do corpo; olha para a direita (`facing` 1) ou esquerda (-1).
## Usado na lagoa, no cartão e no almanaque. Quem manda é quem usa: `swim(delta, speed)` a cada quadro.

var fish_id := ""
var facing := 1.0          ## alvo: 1 direita, -1 esquerda; a virada é um achatamento curto, nunca um estalo
var length := 0.0          ## comprimento do desenho em u (0 = tamanho natural da peça)
var pull := false : set = set_pull

var _phase := 0.0
var _face := 1.0
var _mat: ShaderMaterial
var _sprite: Sprite2D
var _shown := ""


func _init(id := "", length_u := 0.0) -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = LakeArt.swim_shader()
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.material = _mat
	add_child(_sprite)
	length = length_u
	_phase = randf() * TAU
	if id != "":
		set_fish(id)


func set_fish(id: String) -> void:
	fish_id = id
	_apply()


func set_pull(value: bool) -> void:
	if pull == value:
		return
	pull = value
	_apply()


func _apply() -> void:
	var piece := LakeArt.fish_piece(fish_id, pull)
	if piece == _shown:
		return
	_shown = piece
	_sprite.texture = LakeArt.tex(piece)
	_sprite.scale = Vector2.ONE * _unit()
	_sprite.position = -LakeArt.anchor(piece, "center", LakeArt.size(piece) * 0.5) * LakeArt.PX * _unit()


## Escala de um pixel da peça para u, respeitando `length`.
func _unit() -> float:
	var width := LakeArt.size(LakeArt.fish_piece(fish_id)).x * LakeArt.PX
	return length / width if length > 0.0 and width > 0.0 else 1.0 / LakeArt.PX


func resize(length_u: float) -> void:
	length = length_u
	_shown = ""
	_apply()


## Ponta da boca no espaço do pai (a linha prende aqui).
func mouth() -> Vector2:
	var piece := LakeArt.fish_piece(fish_id, pull)
	var local := (LakeArt.anchor(piece, "mouth") - LakeArt.anchor(piece, "center")) * LakeArt.PX * _unit()
	return transform * local


func swim(delta: float, speed := 40.0, amount := 1.0) -> void:
	_phase = fmod(_phase + delta * (3.0 + speed * 0.09), TAU)
	var wanted := signf(facing) if facing != 0.0 else 1.0
	_face = wanted if delta <= 0.0 else move_toward(_face, wanted, delta / 0.06)
	var turn := _face if absf(_face) > 0.12 else 0.12 * (signf(_face) if _face != 0.0 else 1.0)
	scale = Vector2(turn, 1.0)
	_mat.set_shader_parameter("phase", _phase)
	_mat.set_shader_parameter("amp", clampf(0.03 + speed * 0.0004, 0.03, 0.09) * amount)


## 0 = às claras, 1 = sombra de peixe desconhecido.
func set_dark(value: float) -> void:
	_mat.set_shader_parameter("dark", value)


func set_water(value: float) -> void:
	_mat.set_shader_parameter("water", value)


func set_bend(value: float) -> void:
	_mat.set_shader_parameter("bend", value)


func set_glow(color: Color, strength: float) -> void:
	_mat.set_shader_parameter("glow_color", Color(color, strength))


## Contorno claro da sombra (para ela não sumir na água escura).
func set_rim(value: float) -> void:
	_mat.set_shader_parameter("rim", value)


## O brilho acende só as partes claras do corpo (o choque do poraquê).
func set_marks(on: bool) -> void:
	_mat.set_shader_parameter("marks", 1.0 if on else 0.0)


## Ponto da peça (`eye`, `tail`...) no espaço do pai.
func point(key: String) -> Vector2:
	var piece := LakeArt.fish_piece(fish_id, pull)
	return transform * ((LakeArt.anchor(piece, key) - LakeArt.anchor(piece, "center")) * LakeArt.PX * _unit())
