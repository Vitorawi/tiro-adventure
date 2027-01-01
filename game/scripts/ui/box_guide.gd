class_name BoxGuide
extends RefCounted
## O tutorial da caixa do Feirante: escolhe qual passo da lição vale agora, olhando a própria caixa (`guide_state()` da
## tela) em vez de seguir uma ordem fixa. Quem já sabe e vai na frente pula as falas; quem volta retoma onde parou.
## A tela da caixa entra no grupo "box_board" e responde: guide_state(), tutorial_rect(id), guide_say(), guide_hush().
## Passo em `week_tutorials.json`: `box` = condições (todas valem), `advance: "tap"` = fala de leitura (uma vez só).

const GROUP := &"box_board"


static func board(tree: SceneTree) -> Control:
	for node: Node in tree.get_nodes_in_group(GROUP):
		if node is Control and (node as Control).is_visible_in_tree() and not node.is_queued_for_deletion():
			return node
	return null


## `state` é o da caixa ({} na cozinha), `read` os passos de leitura já ouvidos, `still` há quantos segundos nada muda.
static func step_for(lesson: Dictionary, state: Dictionary, read: Array, still: float, seen: Callable) -> int:
	var stages: Array = lesson.steps
	for i in stages.size():
		var stage: Dictionary = stages[i]
		if str(stage.get("advance", "")) == "tap" and i in _ints(read):
			continue
		if holds(stage.get("box", {}), state, still) and bool(seen.call(str(stage.target))):
			return i
	return -1


static func holds(rule: Dictionary, state: Dictionary, still: float) -> bool:
	for key: String in rule:
		match key:
			"phase":
				if str(state.get("phase", "")) != str(rule.phase): return false
			"filled":
				if int(state.get("filled", -1)) != int(rule.filled): return false
			"min":
				if int(state.get("filled", -1)) < int(rule.min): return false
			"still":
				if still < float(rule.still): return false
			_:
				if bool(state.get(key, false)) != bool(rule[key]): return false
	return true


## O save guarda números como decimais.
static func _ints(values: Array) -> Array:
	return values.map(func(value: Variant) -> int: return int(value))
