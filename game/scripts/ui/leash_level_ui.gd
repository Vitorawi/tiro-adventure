extends RefCounted
## Níveis do Passear junto na interface: a patinha do nível (bronze 1-3, prata 4-6, ouro 7-9, com coroa no 10; creme = ainda falta), painel "Níveis — <caminho>"
## (agora o detalhe do caminho em `WalkBox`) e a faixa de início do passeio.
## Só monta; as regras e os números moram em `leash.json` e no `GameState` (`leash_level*`). Sem `class_name`: carregue com preload.

const BRONZE := Color("c98a52")
const SILVER := Color("c4ccd6")
const GOLD := Color("f2c14e")
const STAR := Color("ffd84a")
const INK := Color("5a3a1e")
const ROW_H := 58.0
const PAWS := "res://assets/sprites/ui/walks/level_%d.png"  # faixas 0 a 3 e, no 4, a que ainda falta
const MISSING := 4

static var _paws := {}


## Faixa de cor do nível: 0 bronze, 1 prata, 2 ouro, 3 coroa (nível 10).
static func band(level: int) -> int:
	var edges: Array = Database.leash.get("texts", {}).get("level_bands", [1, 4, 7, 10])
	var result := 0
	for n in edges.size():
		if level >= int(edges[n]):
			result = n
	return result


static func band_color(level: int) -> Color:
	return [BRONZE, SILVER, GOLD, STAR][band(level)]


## Patinha com o número do nível. `px` = largura desenhada; o controle tem pelo menos 44 de lado quando é tocável.
## Com `on_tap` vira botão; `missing` = nível que ainda falta (creme).
static func medal(level: int, px: float, node_name: String = "LevelMedal", on_tap: Callable = Callable(), missing: bool = false) -> Control:
	var side := maxf(px, 44.0) if on_tap.is_valid() else px
	var node := Control.new()
	node.name = node_name
	node.custom_minimum_size = Vector2(side, side)
	node.size = Vector2(side, side)
	node.set_meta("level", level)
	node.set_meta("band", band(level))
	node.mouse_filter = Control.MOUSE_FILTER_STOP if on_tap.is_valid() else Control.MOUSE_FILTER_IGNORE
	node.draw.connect(func() -> void: _draw_medal(node, level, px, Vector2(-1.0, -1.0), missing))
	if on_tap.is_valid():
		node.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			var touch := event as InputEventScreenTouch
			if (click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT) or (touch != null and touch.pressed):
				node.accept_event()
				Motion.bounce(node)
				on_tap.call())
	return node


static func _draw_medal(node: Control, level: int, px: float, at_center: Vector2 = Vector2(-1.0, -1.0), missing: bool = false) -> void:
	var center := node.size * 0.5 if at_center.x < 0.0 else at_center
	var kind := MISSING if missing else band(level)
	if not _paws.has(kind):
		_paws[kind] = load(PAWS % kind)
	var art := _paws[kind] as Texture2D
	var foot := center.y + px * 0.462  # o pé fica no mesmo lugar em todas; a coroa do 10 sobe
	var tall := px * art.get_height() / art.get_width()
	node.draw_texture_rect(art, Rect2(center.x - px * 0.5, foot - tall, px, tall), false)
	var font: Font = HomeUi.theme(18).default_font
	var size_px := maxi(11, roundi(px * (0.4 if level >= 10 else 0.46)))
	var text := str(level)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var at := Vector2(center.x - width * 0.5, foot - px * 0.3 + size_px * 0.35)
	if missing:
		node.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color("6b4526"))
		return
	node.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, maxi(4, roundi(px * 0.14)), INK)
	node.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color.WHITE)


# --- O que muda em cada nível (tirado da tabela do leash.json) -------------------------------------------------------

## Ids do que muda ao chegar no nível `n` (comparado com o anterior): scare, hard_chain, hard, warn, powers e sempre speed.
static func changes(n: int) -> Array[String]:
	var table: Array = Database.leash.get("game", {}).get("levels", [])
	var result: Array[String] = []
	if n < 2 or n > table.size():
		return result
	var now: Dictionary = table[n - 1]
	var before: Dictionary = table[n - 2]
	if int(now.get("extra_scares", 0)) > int(before.get("extra_scares", 0)):
		result.append("scare")
	if bool(now.get("hard_chain", false)) and not bool(before.get("hard_chain", false)):
		result.append("hard_chain")
	if int(now.get("max_difficulty", 0)) > int(before.get("max_difficulty", 0)):
		result.append("hard")
	if float(now.get("warn_delta", 0.0)) < float(before.get("warn_delta", 0.0)):
		result.append("warn")
	if int(now.get("powers_max", 0)) < int(before.get("powers_max", 0)) or float(now.get("power_chance", 0.0)) < float(before.get("power_chance", 0.0)):
		result.append("powers")
	result.append("speed")
	return result


## A novidade principal do nível (para a faixa de início): "Mais rápido!", "Agora com +1 susto!"...
static func news(n: int) -> String:
	var texts: Dictionary = Database.leash.get("texts", {})
	var ids := changes(n)
	for id: String in texts.get("level_news_order", []):
		if id in ids:
			return str(texts.get("level_news", {}).get(id, ""))
	return ""


## Tem novidade diferente de "mais rápido"? (a faixa de início só fala disso quando há)
static func has_news(n: int) -> bool:
	return changes(n).size() > 1


static func change_line(n: int) -> String:
	var texts: Dictionary = Database.leash.get("texts", {}).get("level_change", {})
	var parts: Array[String] = []
	var ids := changes(n)
	for id: String in ids:
		if id == "speed" and ids.size() > 1:
			continue  # "Mais rápido" vale para todo nível: só aparece quando é a única mudança
		parts.append(str(texts.get(id, "")))
	return " · ".join(parts)


