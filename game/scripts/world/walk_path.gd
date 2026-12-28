class_name WalkPath
extends RefCounted
## Caminho liso a partir dos pontos da grade (puro, sem cena). `free(a, b)` diz se o segmento inteiro está no chão.
## Passos (docs/plans/isometrico/01_ANDAR.md): esticar o barbante, afastar das quinas, arredondar e amostrar.

## Distância entre amostras (px da sala).
const SPACING := 3.0
const PUSHES: Array[float] = [14.0, 10.0, 6.0]
const ROUND_MAX := 30.0
const ROUND_HALVINGS := 3
## O caminho liso não passa deste fator do caminho da grade (senão refaz sem afastar das quinas).
const LENGTH_LIMIT := 1.02
## Virada entre amostras acima disto é alisada (média com as vizinhas, sempre dentro do chão).
const KINK_DEGREES := 12.0
const KINK_REACH := 5
const KINK_PASSES := 12


static func build(raw: PackedVector2Array, start: Vector2, free: Callable) -> PackedVector2Array:
	if raw.is_empty():
		return PackedVector2Array()
	var taut := _pull(_chain(raw, start, free), free)
	var limit := length(raw) * LENGTH_LIMIT + start.distance_to(raw[0])
	var samples := _resample(_round(_push(taut, free), free))
	if length(samples) > limit:
		samples = _resample(_round(taut, free))
	return _relax(samples, free)


static func length(points: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	return total


## Começa na posição exata de quem anda; o primeiro ponto da grade sai se o seguinte já está à vista.
static func _chain(raw: PackedVector2Array, start: Vector2, free: Callable) -> PackedVector2Array:
	var from := 1 if raw.size() >= 2 and free.call(start, raw[1]) else 0
	var chain := PackedVector2Array([start])
	for i in range(from, raw.size()):
		if raw[i].distance_to(chain[chain.size() - 1]) > 0.01:
			chain.append(raw[i])
	return chain


## Esticar o barbante: do ponto atual, o mais distante alcançável em linha reta (busca exponencial + binária).
static func _pull(points: PackedVector2Array, free: Callable) -> PackedVector2Array:
	if points.size() < 3:
		return points
	var result := PackedVector2Array([points[0]])
	var i := 0
	var last := points.size() - 1
	while i < last:
		var best := i + 1  # o vizinho da grade sempre vale
		var step := 2
		var blocked := -1
		while best < last:
			var probe := mini(i + step, last)
			if free.call(points[i], points[probe]):
				best = probe
				step *= 2
			else:
				blocked = probe
				break
		while blocked - best > 1:
			var middle := (best + blocked) >> 1
			if free.call(points[i], points[middle]):
				best = middle
			else:
				blocked = middle
		result.append(points[best])
		i = best
	return result


## Cada quina interna tenta sair um pouco para fora da curva (longe do obstáculo que ela contorna).
static func _push(points: PackedVector2Array, free: Callable) -> PackedVector2Array:
	var result := points.duplicate()
	for i in range(1, result.size() - 1):
		var before := result[i - 1]
		var corner := result[i]
		var after := result[i + 1]
		var inner := (before - corner).normalized() + (after - corner).normalized()
		if inner.length() < 0.05:
			continue  # quase em linha reta
		var outward := -inner.normalized()
		for push: float in PUSHES:
			var moved := corner + outward * push
			if free.call(before, moved) and free.call(moved, after):
				result[i] = moved
				break
	return result


## Cada quina vira uma curva quadrática; se ela sair do chão, encolhe.
static func _round(points: PackedVector2Array, free: Callable) -> PackedVector2Array:
	if points.size() < 3:
		return points
	var result := PackedVector2Array([points[0]])
	for i in range(1, points.size() - 1):
		var corner := points[i]
		var to_before := points[i - 1] - corner
		var to_after := points[i + 1] - corner
		# O trecho entre duas quinas é dividido entre as duas curvas; o primeiro e o último são só de uma.
		var before := to_before.length() * (1.0 if i == 1 else 0.5)
		var after := to_after.length() * (1.0 if i == points.size() - 2 else 0.5)
		var reach := minf(ROUND_MAX, minf(before, after))
		var curve := PackedVector2Array()
		for attempt in ROUND_HALVINGS + 1:
			curve = _curve(corner + to_before.normalized() * reach, corner, corner + to_after.normalized() * reach, free)
			if not curve.is_empty():
				break
			reach *= 0.5
		if curve.is_empty():
			result.append(corner)
		else:
			result.append_array(curve)
	result.append(points[points.size() - 1])
	return result


## Pontos da curva, ou vazio se algum pedaço (ou a ligação reta até ela) sair do chão livre.
static func _curve(a: Vector2, control: Vector2, b: Vector2, free: Callable) -> PackedVector2Array:
	var pieces := maxi(4, ceili((a.distance_to(control) + control.distance_to(b)) / 2.0))
	var curve := PackedVector2Array([a])
	for k in range(1, pieces + 1):
		var t := float(k) / pieces
		var point := a.lerp(control, t).lerp(control.lerp(b, t), t)
		if not free.call(curve[curve.size() - 1], point):
			return PackedVector2Array()
		curve.append(point)
	return curve


## Quinas que a curva não resolveu (trechos curtos colados): aproxima cada amostra da vizinhança da média das duas
## ao lado enquanto couber no chão. Só encurta; as pontas não se movem.
static func _relax(points: PackedVector2Array, free: Callable) -> PackedVector2Array:
	var result := points.duplicate()
	var limit := cos(deg_to_rad(KINK_DEGREES))
	var moved := false
	for pass_index in KINK_PASSES:
		var targets: Array[int] = []
		var next := 1
		for i in range(1, result.size() - 1):
			var a := result[i] - result[i - 1]
			var b := result[i + 1] - result[i]
			if a.length_squared() > 0.5 and b.length_squared() > 0.5 and a.normalized().dot(b.normalized()) < limit:
				for k in range(maxi(next, i - KINK_REACH), mini(result.size() - 1, i + KINK_REACH + 1)):
					targets.append(k)
				next = maxi(next, i + KINK_REACH + 1)
		if targets.is_empty():
			break
		var changed := false
		for i: int in targets:
			var middle := (result[i - 1] + result[i + 1]) * 0.5
			if middle.distance_squared_to(result[i]) > 0.0004 and free.call(result[i - 1], middle) and free.call(middle, result[i + 1]):
				result[i] = middle
				changed = true
				moved = true
		if not changed:
			break
	return _resample(result) if moved else result


## Uma amostra a cada SPACING px de comprimento; o último trecho pode ser menor. O destino é exato.
static func _resample(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() < 2:
		return points
	var result := PackedVector2Array([points[0]])
	var carried := 0.0
	for i in range(1, points.size()):
		var a := points[i - 1]
		var segment := a.distance_to(points[i])
		if segment <= 0.0:
			continue
		var at := SPACING - carried
		while at <= segment:
			result.append(a.lerp(points[i], at / segment))
			at += SPACING
		carried = segment - (at - SPACING)
	var goal := points[points.size() - 1]
	if result.size() > 1 and result[result.size() - 1].distance_to(goal) < 0.5:
		result[result.size() - 1] = goal
	else:
		result.append(goal)
	return result
