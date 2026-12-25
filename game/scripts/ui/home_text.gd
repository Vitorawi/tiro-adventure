class_name HomeText
extends RefCounted
## Texto da home que sempre cabe: escolhe o maior tamanho da lista em que a frase entra na largura e no número de
## linhas, com as linhas equilibradas (nada de palavra sozinha embaixo). Guarda a conta: trocar de nome na roda ou de
## frase na faixa não recalcula. O rótulo continua sendo um `Label` comum (testes e "Texto maior" enxergam).

static var _cache: Dictionary = {}


static func font() -> Font:
	return load(HomeUi.FONT) as Font


static func width_of(text: String, px: int) -> float:
	return font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


static func height_of(lines: int, px: int) -> float:
	return font().get_height(px) * lines - (lines - 1)  # `line_spacing` -1 do `fit`


## Põe `text` em `label` e devolve {px, lines, width}. `sizes` vai do maior para o menor; se nem o menor couber em
## `max_lines`, fica no menor com as linhas que precisar (quem chama aumenta a caixa ou escolhe um texto mais curto).
static func fit(label: Label, text: String, width: float, sizes: Array[int], max_lines: int = 2) -> Dictionary:
	var key := "%s|%.1f|%s|%d" % [text, width, sizes, max_lines]
	if not _cache.has(key):
		_cache[key] = _solve(text, width, sizes, max_lines)
	var plan: Dictionary = _cache[key]
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_constant_override("line_spacing", -1)
	HomeUi.resize(label, int(plan.px))
	label.text = str(plan.text)
	label.set_meta("lines_over", int(plan.lines) > max_lines)  # não coube nem na menor letra: as capturas acusam
	return plan


static func _solve(text: String, width: float, sizes: Array[int], max_lines: int) -> Dictionary:
	for px: int in sizes:
		var lines := _wrap(text, width, px)
		if (lines.size() <= max_lines and _widest(lines, px) <= width) or px == sizes[-1]:
			return _balanced(text, width, px, lines)
	return {"px": 14, "lines": 1, "width": 0.0, "text": text}


## Menor largura que ainda dá o mesmo número de linhas.
static func _balanced(text: String, width: float, px: int, lines: PackedStringArray) -> Dictionary:
	if lines.size() > 1:
		var low := 20.0
		var high := width
		while high - low > 1.0:
			var middle := (low + high) * 0.5
			if _wrap(text, middle, px).size() > lines.size() or _widest(_wrap(text, middle, px), px) > middle: low = middle
			else: high = middle
		lines = _wrap(text, high, px)
	return {"px": px, "lines": lines.size(), "width": _widest(lines, px), "text": "\n".join(lines)}


static func _wrap(text: String, width: float, px: int) -> PackedStringArray:
	var out: PackedStringArray = []
	var current := ""
	for word: String in text.split(" ", false):
		var next := word if current == "" else current + " " + word
		if current != "" and width_of(next, px) > width:
			out.append(current)
			current = word
		else:
			current = next
	out.append(current)
	return out


static func _widest(lines: PackedStringArray, px: int) -> float:
	var result := 0.0
	for line: String in lines:
		result = maxf(result, width_of(line, px))
	return result
