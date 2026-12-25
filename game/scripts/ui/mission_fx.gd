class_name MissionFx
extends Control
## A camada do que voa nas Missões, na faixa e na tela: a pessoa trocando de lugar, prêmios, moedinhas, ossinho, carimbos,
## faíscas e corações. Fica na casca, acima das telas e da faixa e abaixo das folhas. Só mostra: quem paga é o `GameState`,
## antes. Os números são os do protótipo aprovado (`build/missoes_prototipo/app.js`; a função de lá vai no comentário).
## Os desenhos são reaproveitados (nada nasce por quadro). Com "Menos animação" nada voa: cada um termina na hora.
## Pontos e retângulos sempre em coordenadas da tela.

const Z := 9
const DIR := "res://assets/sprites/ui/missions/"
const FLY := [0.45, 0.05, 0.55, 0.95]
const HOP := [0.4, 0.05, 0.3, 1.0]
const SLAM := [0.55, 0.0, 0.9, 0.45]
const COIN_FALL := [0.5, 0.0, 0.8, 0.6]
const TILTS: Array[float] = [-12.0, 8.0, -6.0, 13.0]
const SPARK := preload("res://assets/sprites/ui/home/step_sparkle.png")
const STAMP := preload("res://assets/sprites/ui/missions/stamp.png")
const WAVE := preload("res://assets/sprites/ui/missions/ui_wave.png")
const HEART := preload("res://assets/sprites/ui/missions/heart.png")

var _anim := HomeAnim.new()
var _pool: Array[TextureRect] = []
var _person_box := Control.new()  # recorta o pé de quem voa: atrás do balão, ou da borda da faixa
var _person := TextureRect.new()
var _stamps: Array[TextureRect] = []
var _hopped := Callable()  # o pouso de quem está voando: vale também quando o voo é cortado


## A camada da casca (criada na primeira vez que alguém precisa).
static func of(host: Node) -> MissionFx:
	var shell := host.get_tree().root.find_child("Main", true, false) as Control
	var parent: Node = shell if shell != null else host.get_tree().root
	var found := parent.get_node_or_null("MissionFx") as MissionFx
	if found == null:
		found = MissionFx.new()
		parent.add_child(found)
	return found


func _init() -> void:
	name = "MissionFx"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = Z
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_anim)
	_person_box.name = "FlyingBox"
	_person_box.clip_contents = true
	_person_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_person_box.visible = false
	add_child(_person_box)
	_person.name = "FlyingPerson"
	_dress(_person, _person_box)
	_person.visible = true
	_person.pivot_offset = Vector2.ZERO


func _dress(node: TextureRect, host: Control = self) -> void:
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.visible = false
	host.add_child(node)


## Um desenho livre da reserva, centrado em `at`, com lado `px`.
func _take(texture: Texture2D, at: Vector2, px: float) -> TextureRect:
	var node: TextureRect = null
	for candidate: TextureRect in _pool:
		if not candidate.visible:
			node = candidate
			break
	if node == null:
		node = TextureRect.new()
		node.name = "Fx_%d" % _pool.size()
		_dress(node)
		_pool.append(node)
	node.texture = texture
	node.texture_filter = UiKit.filter_for(texture)
	node.size = Vector2.ONE * px
	node.pivot_offset = node.size / 2.0
	node.position = at - node.size / 2.0
	node.scale = Vector2.ONE
	node.rotation = 0.0
	node.modulate = Color.WHITE
	node.visible = true
	move_child(node, -1)
	return node


func _drop(node: TextureRect) -> void:
	_anim.stop(node)
	node.visible = false
	node.texture = null


## Nada voando (os testes e a troca de aba perguntam).
func busy() -> bool:
	return _anim.busy()


## Para tudo e guarda os desenhos: a tela mudou no meio.
func clear() -> void:
	for node: TextureRect in _pool:
		if node.visible:
			_drop(node)
	_stamps.clear()
	_anim.stop(_person)
	_land()


## Pousou (ou o voo foi cortado): quem o esperava aparece no lugar dele.
func _land() -> void:
	_person_box.visible = false
	var done := _hopped
	_hopped = Callable()
	if done.is_valid():
		done.call()


# --- A pessoa -----------------------------------------------------------------------

## Quem está na faixa pula para o meio, e volta (`up`) quando você vai. `feet` = quanto do pé fica escondido na saída e
## no pouso (atrás do balão ou da borda da faixa): nada aparece nem some de repente. Protótipo: `hop`.
func hop(texture: Texture2D, from: Rect2, to: Rect2, up: bool, done := Callable(), feet := Vector2.ZERO) -> void:
	_land()
	_hopped = done
	_person.texture = texture
	_person.texture_filter = UiKit.filter_for(texture)
	var big := to if to.size.y > from.size.y else from
	_person.size = big.size
	_person.position = Vector2.ZERO
	_person_box.visible = true
	move_child(_person_box, -1)
	var a := from.size.y / big.size.y
	var b := to.size.y / big.size.y
	var middle := (from.position + to.position) / 2.0 + (Vector2(-14.0, -34.0) if up else Vector2(22.0, -6.0))
	_anim.run(_person, 430.0, func(p: float) -> void:
		_person_box.position = HomeAnim.keys([0.0, 0.5, 1.0], [from.position, middle, to.position], p)
		var zoom := float(HomeAnim.keys([0.0, 0.5, 1.0], [a, (a + b) / 2.0, b], p))
		_person.scale = Vector2.ONE * zoom
		_person_box.size = big.size * zoom - Vector2(0.0, float(HomeAnim.keys([0.0, 0.12, 0.8, 1.0], [feet.x, 0.0, 0.0, feet.y], p))), HOP, 0.0, _land)


# --- O que voa ----------------------------------------------------------------------

## Do lugar até o destino, por cima. Protótipo: `fly`.
func fly(texture: Texture2D, from: Vector2, to: Vector2, px: float, ms: float = 620.0, up: float = 46.0, done := Callable(), delay: float = 0.0) -> void:
	_arc(_take(texture, from, px), from, to, ms, [0.0, 0.45, 1.0], Vector2(0.4, 0.4), up, [0.4, 1.25, 0.62], done, delay)


## O próprio desenho sai do lugar dele e voa (quem chama esconde o original): nunca um pequeno em cima do grande. Protótipo: `launch`.
func launch(texture: Texture2D, from: Rect2, to: Vector2, ms: float = 640.0, up: float = 40.0, done := Callable(), delay: float = 0.0) -> void:
	var px := maxf(from.size.x, from.size.y)
	_arc(_take(texture, from.get_center(), px), from.get_center(), to, ms, [0.0, 0.38, 1.0], Vector2(0.3, 0.3), up, [1.0, 1.12, minf(1.0, 26.0 / px)], done, delay)


func _arc(node: TextureRect, from: Vector2, to: Vector2, ms: float, at: Array, part: Vector2, up: float, scales: Array, done: Callable, delay: float) -> void:
	var way := to - from
	var top := Vector2(way.x * part.x, minf(way.y * part.y, 0.0) - up)
	var corner := node.position
	_anim.run(node, ms, func(p: float) -> void:
		node.position = corner + (HomeAnim.keys(at, [Vector2.ZERO, top, way], p) as Vector2)
		node.scale = Vector2.ONE * float(HomeAnim.keys(at, scales, p)), FLY, delay, func() -> void:
		_drop(node)
		if done.is_valid(): done.call())


## Quantas moedinhas representam o valor.
static func coin_count(amount: int) -> int:
	return clampi(roundi(amount / 3.0), 5, 14)


## As moedas saltam em roda e entram no contador uma a uma: `land(parte)` a cada uma (as partes somam o valor). Protótipo: `coins`.
func coins(amount: int, from: Vector2, to: Vector2, spread: float = 1.0, land := Callable(), done := Callable()) -> void:
	var count := coin_count(amount)
	var texture := QuestArt.icon("coin")
	for i in count:
		var angle := TAU * i / count + 0.6
		var out := Vector2(cos(angle) * 34.0, sin(angle) * 26.0 - 8.0) * spread
		var part := roundi(amount * (i + 1.0) / count) - roundi(amount * float(i) / count)
		var node := _take(texture, from, 24.0)
		var corner := node.position
		var way := to - from
		_anim.run(node, 640.0 + i * 70.0, func(p: float) -> void:
			if p < 0.34:
				node.position = corner + out * (p / 0.34)
				node.scale = Vector2.ONE * lerpf(0.2, 1.1, p / 0.34)
			else:
				var fall := HomeAnim.bezier(COIN_FALL, (p - 0.34) / 0.66)
				node.position = corner + out.lerp(way, fall)
				node.scale = Vector2.ONE * lerpf(1.1, 0.72, fall), HomeAnim.EASE_OUT, 0.0, func() -> void:
			_drop(node)
			if land.is_valid(): land.call(part)
			if i == count - 1 and done.is_valid(): done.call())


# --- O carimbo ----------------------------------------------------------------------

## A patinha carimba: cai, bate, solta a onda e as faíscas, e fica até `clear_stamps`. `alone` = um só, maior. Protótipo: `stamp`.
func stamp(at: Vector2, px: float, order: int = 0, alone: bool = true, hit := Callable()) -> void:
	var node := _take(STAMP, at, px)
	node.rotation_degrees = TILTS[order % TILTS.size()]
	_stamps.append(node)
	var from := 2.6 if alone else (1.7 if px > 50.0 else 1.6)
	_anim.run(node, 165.0, func(p: float) -> void:
		node.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.4, 1.0], [from, 1.0 + (from - 1.0) * 0.62, 0.9], p))
		node.modulate.a = float(HomeAnim.keys([0.0, 0.4, 1.0], [0.0, 0.6, 1.0], p)), SLAM, 0.0, func() -> void:
		Haptics.success()
		_wave(at, px, 1.8 if alone else 1.35)
		sparks(at, 8, px * 0.9)
		_anim.run(node, 180.0, func(p: float) -> void:
			node.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.5, 1.0], [0.9, 1.07, 1.0], p)))
		if hit.is_valid(): hit.call())


func _wave(at: Vector2, px: float, far: float) -> void:
	var node := _take(WAVE, at, px)
	_anim.run(node, 430.0, func(p: float) -> void:
		node.scale = Vector2.ONE * lerpf(0.6, far, p)
		node.modulate.a = lerpf(0.95, 0.0, p), HomeAnim.EASE_OUT, 0.0, _drop.bind(node))


func clear_stamps() -> void:
	for node: TextureRect in _stamps:
		if not node.visible:
			continue
		_anim.run(node, 170.0, func(p: float) -> void: node.modulate.a = 1.0 - p, HomeAnim.EASE, 0.0, _drop.bind(node))
	_stamps.clear()


# --- Brilho -------------------------------------------------------------------------

## Faíscas em roda. Protótipo: `sparks`.
func sparks(at: Vector2, count: int = 6, far: float = 54.0) -> void:
	if Motion.reduced:
		return
	var wide := far > 60.0
	for i in count:
		var way := Vector2.from_angle(TAU * i / count) * far
		var node := _take(SPARK, at, 20.0 if wide else 14.0)
		var corner := node.position
		_anim.run(node, 950.0 if wide else 650.0, func(p: float) -> void:
			node.position = corner + way * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.0, 0.78, 1.0], p))
			node.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.2, 1.0, 0.0], p))
			node.modulate.a = float(HomeAnim.keys([0.0, 0.6, 1.0], [1.0, 1.0, 0.0], p)), HomeAnim.EASE_OUT, 0.0, _drop.bind(node))


## Corações que sobem. Protótipo: `hearts`.
func hearts(count: int, at: Vector2, spread: float = 120.0) -> void:
	if Motion.reduced:
		return
	for i in count:
		var from := at + Vector2(randf_range(-0.5, 0.5) * spread, randf_range(-0.5, 0.5) * spread * 0.4)
		var drift := randf_range(-20.0, 20.0)
		var node := _take(HEART, from, randf_range(18.0, 34.0))
		var corner := node.position
		_anim.run(node, randf_range(1300.0, 1800.0), func(p: float) -> void:
			node.position = corner + (HomeAnim.keys([0.0, 0.25, 1.0], [Vector2(0.0, 16.0), Vector2.ZERO, Vector2(drift, -84.0)], p) as Vector2)
			node.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.25, 1.0], [0.0, 1.15, 0.8], p))
			node.modulate.a = float(HomeAnim.keys([0.0, 0.25, 1.0], [0.0, 1.0, 0.0], p)), HomeAnim.EASE_OUT, i * 80.0, _drop.bind(node))
