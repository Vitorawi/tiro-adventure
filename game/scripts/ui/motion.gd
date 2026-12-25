class_name Motion
extends RefCounted
## Microanimações da interface, todas por Tween (sem shaders nem AnimationPlayer).
## Tempos e curvas fixos em docs/plans/interface/01_REGRAS_E_ESTILO.md (seção C).
## Regras: pivô no centro, nunca animar `size` de container (só scale/position/modulate) e a animação
## nunca bloqueia o toque. Cada função devolve o Tween (para parar um `pulse`, por exemplo).

## Com `reduced` ligado, as funções aplicam o estado final na hora, sem animar.
## Desligado por padrão; "Menos animação" nas configurações liga (SaveManager lê de settings.json).
static var reduced := false

const PRESS_DOWN := 0.08
const PRESS_UP := 0.14
const POP_IN := 0.22
const POP_OUT := 0.14
const SLIDE := 0.26
const BOUNCE := 0.25
const PULSE := 0.9
const COUNT := 0.5
const SHAKE := 0.24
const FLOAT := 0.7
const FLY := 0.45
const SHEET_IN := 0.26
const SHEET_OUT := 0.18
const TRAY_IN := 0.18
## Efeitos do jogo ficam acima do cenário, abaixo das abas (6), HUD (8) e painéis (10).
const WORLD_FX_Z := 5
const FADE := 0.12  # conteúdo novo entrando num painel que já está aberto
const RESIZE := 0.18  # painel que acompanha o tamanho do conteúdo (e volta ao lugar depois de arrastado)
const CLOSE := 0.2  # painel que desce ao fechar
const TAB := 0.15  # aba que sobe/desce ao ser escolhida
const CAMERA := 0.25  # câmera do mundo deslizando/aproximando (duplo toque, "Ir", centralizar)
const SETTLE := 0.2  # mundo voltando ao limite depois de arrastado além da borda
const WORLD_BOUNCE := 2.0  # intervalo dos pulinhos dos balões prontos
const WORLD_CAPTION := 2.0  # tempo visível depois de tocar no canteiro
const WORLD_LABELS := 4.0  # apresentação dos nomes nas duas primeiras visitas


## Pivô no centro para Controls (Node2D já gira/escala pela origem).
static func _pivot(node: CanvasItem) -> void:
	if node is Control:
		(node as Control).pivot_offset = (node as Control).size / 2.0


## Tween já encerrado: devolvido quando `reduced` está ligado, para quem guarda/mata o resultado.
static func _finished(node: Node) -> Tween:
	var tween := node.create_tween()
	tween.kill()
	return tween


## Botão que afunda ao tocar: escala 0,96 ao apertar e volta ao soltar. Só conecta os sinais.
static func press(button: BaseButton) -> void:
	button.button_down.connect(func() -> void:
		if reduced: return
		_pivot(button)
		button.create_tween().tween_property(button, "scale", Vector2.ONE * 0.96, PRESS_DOWN))
	button.button_up.connect(func() -> void:
		if reduced:
			button.scale = Vector2.ONE
			return
		_pivot(button)
		button.create_tween().tween_property(button, "scale", Vector2.ONE, PRESS_UP) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


## Aparece crescendo de `from` (0,6) a 1,0 com o alfa de 0 a 1.
static func pop_in(node: CanvasItem, target_scale: Vector2 = Vector2.ONE, from: float = 0.6) -> Tween:
	if reduced:
		node.set("scale", target_scale)
		node.modulate.a = 1.0
		return _finished(node)
	_pivot(node)
	node.set("scale", target_scale * from)
	node.modulate.a = 0.0
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", target_scale, POP_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "modulate:a", 1.0, POP_IN)
	return tween


## Voo em arco; coordenadas locais no pai do nó, destino aplicado imediatamente com Menos animação.
static func fly_arc(node: CanvasItem, from: Vector2, to: Vector2, seconds: float = FLY) -> Tween:
	if reduced:
		node.set("position", to)
		return _finished(node)
	node.set("position", from)
	var control := (from + to) / 2.0 - Vector2(0, 80)
	var tween := node.create_tween()
	# O voo e o efeito de chegada podem terminar no mesmo quadro. Só o id atravessa
	# o callback não retém uma captura de nó que pode ser liberado durante a chegada.
	tween.tween_method(_arc_at.bind(node.get_instance_id(), from, control, to), 0.0, 1.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	return tween


static func _arc_at(t: float, node_id: int, from: Vector2, control: Vector2, to: Vector2) -> void:
	var node := instance_from_id(node_id) as CanvasItem
	if is_instance_valid(node):
		node.set("position", (1.0 - t) * (1.0 - t) * from + 2.0 * (1.0 - t) * t * control + t * t * to)


static func stagger_in(nodes: Array, gap: float = 0.03) -> void:
	for i in nodes.size():
		var node := nodes[i] as CanvasItem
		if not is_instance_valid(node): continue
		if reduced:
			pop_in(node)
		else:
			node.modulate.a = 0.0
			var tween := node.create_tween()
			tween.tween_interval(i * gap)
			tween.tween_callback(_pop_if_alive.bind(node.get_instance_id()))


static func _pop_if_alive(node_id: int) -> void:
	var node := instance_from_id(node_id) as CanvasItem
	if is_instance_valid(node) and node.is_inside_tree():
		pop_in(node)


## Aparece só com o alfa de 0 a 1 (troca de conteúdo dentro de um painel aberto).
static func fade_in(node: CanvasItem) -> Tween:
	if reduced:
		node.modulate.a = 1.0
		return _finished(node)
	node.modulate.a = 0.0
	var tween := node.create_tween()
	tween.tween_property(node, "modulate:a", 1.0, FADE)
	return tween


## Some encolhendo para 0,8 com o alfa indo a 0; `free` remove o nó no fim.
static func pop_out(node: CanvasItem, free: bool = true) -> Tween:
	if reduced:
		node.modulate.a = 0.0
		if free:
			node.queue_free()
		return _finished(node)
	_pivot(node)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector2.ONE * 0.8, POP_OUT)
	tween.tween_property(node, "modulate:a", 0.0, POP_OUT)
	if free:
		tween.chain().tween_callback(node.queue_free)
	return tween


## Sobe de `from_y` pixels abaixo até a posição atual do nó.
static func slide_up(node: Control, from_y: float = 80.0) -> Tween:
	if reduced:
		return _finished(node)
	var target := node.position.y
	node.position.y = target + from_y
	var tween := node.create_tween()
	tween.tween_property(node, "position:y", target, SLIDE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return tween


## Pulinho: sobe 6 px e volta.
static func bounce(node: CanvasItem) -> Tween:
	if reduced:
		return _finished(node)
	var base_y: float = node.position.y
	var tween := node.create_tween()
	tween.tween_property(node, "position:y", base_y - 6.0, BOUNCE / 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "position:y", base_y, BOUNCE / 2.0).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	return tween


## Pulsar contínuo 1,00 ↔ 1,04. Devolve o Tween: `kill()` para parar (e devolva `scale` a Vector2.ONE).
static func pulse(node: CanvasItem) -> Tween:
	if reduced:
		return _finished(node)
	_pivot(node)
	var tween := node.create_tween().set_loops()
	tween.tween_property(node, "scale", Vector2.ONE * 1.04, PULSE / 2.0).set_trans(Tween.TRANS_SINE)
	tween.tween_property(node, "scale", Vector2.ONE, PULSE / 2.0).set_trans(Tween.TRANS_SINE)
	return tween


## Número que conta de `from` a `to`; `fmt` recebe um inteiro (ex.: "%d", "+%d", "%d/6").
static func count_up(label: Label, from: int, to: int, fmt: String = "%d") -> Tween:
	if reduced or from == to:
		label.text = fmt % to
		return _finished(label)
	label.text = fmt % from
	var tween := label.create_tween()
	tween.tween_method(_count_at.bind(label.get_instance_id(), fmt), float(from), float(to), COUNT) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_count_at.bind(float(to), label.get_instance_id(), fmt))
	return tween


static func _count_at(value: float, label_id: int, fmt: String) -> void:
	var label := instance_from_id(label_id) as Label
	if is_instance_valid(label):
		label.text = fmt % roundi(value)


## "Não dá": balança 4 px para os lados três vezes.
static func shake(node: CanvasItem) -> Tween:
	Haptics.error()
	if reduced:
		return _finished(node)
	Padlock.swing_inside(node)
	var base_x: float = node.position.x
	var step := SHAKE / 6.0
	var tween := node.create_tween()
	for side: float in [4.0, -4.0, 4.0, -4.0, 4.0]:
		tween.tween_property(node, "position:x", base_x + side, step)
	tween.tween_property(node, "position:x", base_x, step)
	return tween


## "+3" que sobe 28 px e some. O rótulo é de `parent` e se apaga sozinho.
static func float_text(parent: Node, pos: Vector2, text: String, color: Color) -> Tween:
	if reduced:
		return _finished(parent)
	var label := Label.new()
	label.text = text
	label.position = pos
	label.z_as_relative = false
	label.z_index = WORLD_FX_Z
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.theme = load("res://assets/theme/main_theme.tres")
	label.theme_type_variation = &"FloatLabel"
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Palette.INK)
	label.add_theme_constant_override("outline_size", 4)
	parent.add_child(label)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", pos.y - 28.0, FLOAT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, FLOAT).set_delay(FLOAT * 0.4)
	tween.chain().tween_callback(label.queue_free)
	return tween


## Entrada escalonada dos prêmios, compartilhada pelas folhas e cartões.
const REWARD_START := 0.28
const REWARD_GAP := 0.08


static func reveal_rewards(container: Container, animate: bool = true) -> void:
	if Motion.reduced or not animate:
		return
	var index := 0
	for child: Node in container.get_children():
		var item := child as Control
		if item == null:
			continue
		item.modulate.a = 0.0
		var tween := item.create_tween()
		tween.tween_interval(REWARD_START + index * REWARD_GAP)
		tween.tween_callback(_show_reward.bind(item.get_instance_id()))
		index += 1


static func _show_reward(item_id: int) -> void:
	var item := instance_from_id(item_id) as Control
	if not is_instance_valid(item) or not item.is_inside_tree():
		return
	Motion.pop_in(item)
	for label: Node in item.find_children("*", "Label", true, false):
		var text := (label as Label).text
		for prefix: String in ["+", "×"]:
			if text.begins_with(prefix) and text.substr(prefix.length()).is_valid_int():
				Motion.count_up(label as Label, 0, text.substr(prefix.length()).to_int(), prefix + "%d")
