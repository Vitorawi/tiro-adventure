class_name LeashRules
extends RefCounted
## Regras puras do Passear junto (plano "Praça e mata", etapa 01): plano da rodada por semente,
## validação do relatório que a tela manda e patinhas. Sem estado, sem autoload.
##
## Plano: {seed, duration, events: [{i, t, kind: "scent"|"scare"|"friend"|"story", id}], story}.
## Relatório: {elapsed, green_ratio, sniffed: [i], held: [i], calmed: [i], greeted: [ids]}.


## Folga (em fração do passeio) para eventos na borda do trecho andado.
const EARLY_MARGIN := 0.03


## Chave do período (manhã/tarde/noite) de um horário local (segundos Unix já no fuso do aparelho).
## A madrugada conta como a noite do dia anterior. `periods` = growth.json → moments.periods.
static func period_key(local: float, periods: Array) -> String:
	if periods.is_empty():
		return ""
	var hour := int(Time.get_time_dict_from_unix_time(int(local)).hour)
	var index := 0
	for i in periods.size():
		if hour >= int(periods[i].start):
			index = i
	var day := int(floorf(local / 86400.0))
	if index == 0 and periods.size() > 1:
		day -= 1
		index = periods.size() - 1
	return Time.get_date_string_from_unix_time(day * 86400) + ":" + str(periods[index].id)


## Gera o plano da rodada. `leash` = bloco `leash` do caminho; `story` = evento de história ativo
## ({id, scare, at, friend, courage, forced_calm}) ou {}. Mesma semente = mesmo plano.
## `buddy` = {id, effect, value} do amigo-parceiro (passeio em dupla) ou {}: `more_scents` soma cheiros, `early_scents`
## junta os cheiros no começo do caminho, `longer_warn` alarga o aviso do susto (o dobro de achados é no fim da rodada).
static func plan(leash: Dictionary, rules: Dictionary, seed: int, story: Dictionary = {}, friend_unlocked: bool = false, buddy: Dictionary = {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var friend: String = str(leash.get("friend", "")) if friend_unlocked else ""
	# O parceiro já vai junto: o amigo do caminho que for ele não aparece de novo para cumprimentar.
	if not buddy.is_empty() and friend == str(buddy.get("id", "")):
		friend = ""
	var friend_t := float(rules.get("friend_at", 0.6))
	var friend_gap := float(rules.get("friend_gap", 0.06))
	var story_t := float(story.get("at", -1.0)) if not story.is_empty() else -1.0
	# A história com o mesmo amigo da rota já apresenta esse amigo: não duplica o cumprimento.
	if not story.is_empty() and str(story.get("friend", "")) == friend:
		friend = ""
	var scent_range: Array = rules.get("scent_range", [0.12, 0.9])
	var scare_range: Array = rules.get("scare_range", [0.25, 0.8])
	var scent_gap := float(rules.get("scent_gap", 0.08))
	var scare_gap := float(rules.get("scare_gap", 0.08))
	var avoid: Array[Vector2] = []  # (tempo, folga mínima)
	if friend != "":
		avoid.append(Vector2(friend_t, friend_gap))
	if story_t >= 0.0:
		avoid.append(Vector2(story_t, scent_gap))
	# Sustos primeiro (faixa mais estreita); cheiros desviam deles e do amigo/história.
	var scare_ids: Array = leash.get("scares", [])
	var scares := _spread(rng, int(leash.get("scare_count", 0)) if not scare_ids.is_empty() else 0, float(scare_range[0]), float(scare_range[1]), scare_gap, avoid)
	var scent_avoid: Array[Vector2] = avoid.duplicate()
	for t in scares:
		scent_avoid.append(Vector2(t, scare_gap))
	var scent_count := int(leash.get("scents", 0))
	var scent_to := float(scent_range[1])
	var effect := str(buddy.get("effect", ""))
	if effect == "more_scents":
		scent_count += int(buddy.get("value", 0))
	elif effect == "early_scents":
		scent_to = maxf(float(scent_range[0]) + 0.3, scent_to - float(buddy.get("value", 0)))
	var scents := _spread(rng, scent_count, float(scent_range[0]), scent_to, scent_gap, scent_avoid)
	var events: Array = []
	for t in scents:
		events.append({"t": t, "kind": "scent", "id": "scent"})
	for t in scares:
		events.append({"t": t, "kind": "scare", "id": str(scare_ids[rng.randi() % scare_ids.size()])})
	if friend != "":
		events.append({"t": friend_t, "kind": "friend", "id": friend})
	if not story.is_empty():
		# O evento de história entra no lugar do susto mais próximo (ou sozinho, se não há susto).
		var nearest := -1
		var best := 9.0
		for i in events.size():
			if events[i].kind == "scare" and absf(float(events[i].t) - story_t) < best:
				best = absf(float(events[i].t) - story_t)
				nearest = i
		if nearest >= 0:
			events.remove_at(nearest)
		events.append({"t": story_t, "kind": "story", "id": str(story.get("id", "")), "scare": str(story.get("scare", "")),
				"friend": str(story.get("friend", "")), "forced_calm": bool(story.get("forced_calm", false))})
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) < float(b.t))
	for i in events.size():
		events[i]["i"] = i
	# `duration` no bloco do caminho vale mais que o padrão (ex.: o primeiro passeio até a Praça é curto).
	var result := {"seed": seed, "duration": int(leash.get("duration", rules.get("duration", 50))), "events": events, "story": story.duplicate(true)}
	if not buddy.is_empty():
		result["buddy"] = buddy.duplicate(true)
		if effect == "longer_warn":
			result["warn_seconds"] = float(rules.get("warn_seconds", 1.0)) + float(buddy.get("value", 0))
	return result


## `count` horários em [from, to], todos a pelo menos `gap` uns dos outros e a `Vector2.y` dos de `avoid`.
static func _spread(rng: RandomNumberGenerator, count: int, from: float, to: float, gap: float, avoid: Array) -> Array[float]:
	var result: Array[float] = []
	var attempts := 0
	while result.size() < count and attempts < 400:
		attempts += 1
		var t := snappedf(rng.randf_range(from, to), 0.01)
		if _fits(t, result, gap, avoid):
			result.append(t)
	# Raro (pedido muito cheio para o espaço): completa em passos regulares, ainda respeitando o mínimo.
	if result.size() < count:
		var step := (to - from) / float(maxi(1, count))
		var t := from + step * 0.5
		while result.size() < count and t <= to:
			if _fits(snappedf(t, 0.01), result, gap, avoid):
				result.append(snappedf(t, 0.01))
			t += gap
	result.sort()
	return result


static func _fits(t: float, placed: Array[float], gap: float, avoid: Array) -> bool:
	for other in placed:
		if absf(other - t) < gap - 0.0001:
			return false
	for entry: Vector2 in avoid:
		if absf(entry.x - t) < entry.y - 0.0001:
			return false
	return true


## Confere o relatório contra o plano. "" = válido; senão o motivo. Não olha o relógio (isso é do GameState).
## `tutorial`: relatório incompleto é aceito (o primeiro passeio não falha), mas índices ainda precisam existir.
static func validate(plan: Dictionary, report: Dictionary, rules: Dictionary, tutorial: bool = false) -> String:
	var events: Array = plan.get("events", [])
	var early := is_early(report)
	if early and tutorial:
		return "O primeiro passeio não termina antes"
	if not tutorial:
		for key: String in ["elapsed", "green_ratio", "sniffed", "held", "calmed", "greeted"]:
			if not report.has(key):
				return "Relatório incompleto: " + key
	var limit := 2.0
	if early:
		if not report.has("progress") or not _is_number(report.progress):
			return "Trecho andado inválido"
		var walked := float(report.progress)
		if walked < float(rules.get("early", {}).get("min", 0.2)) or walked > 1.0:
			return "Trecho andado fora do permitido"
		limit = walked + EARLY_MARGIN
	if report.has("elapsed"):
		if not _is_number(report.elapsed):
			return "Tempo inválido"
		if early:
			var shortfall := float(plan.get("duration", rules.get("duration", 50))) * early_progress(report) * float(rules.get("early", {}).get("slack", 0.9)) - 1.0
			if float(report.elapsed) < shortfall:
				return "Tempo menor que o trecho andado"
		elif not tutorial and float(report.elapsed) < float(rules.get("min_seconds", 25)):
			return "Passeio curto demais"
	if report.has("green_ratio"):
		if not _is_number(report.green_ratio) or float(report.green_ratio) < 0.0 or float(report.green_ratio) > 1.0:
			return "Ritmo inválido"
	for key: String in ["sniffed", "held", "calmed"]:
		if not _valid_indexes(report.get(key, [])):
			return "Lista de eventos inválida"
	var sniffed := _ints(report.get("sniffed", []))
	var held := _ints(report.get("held", []))
	var calmed := _ints(report.get("calmed", []))
	if early:
		for index: int in sniffed + held + calmed:
			if index >= 0 and index < events.size() and float(events[index].t) > limit:
				return "Evento fora do trecho andado: %d" % index
	for index: int in sniffed:
		if not _is_kind(events, index, ["scent"]):
			return "Cheiro inexistente: %d" % index
	for index: int in held:
		if not _is_kind(events, index, ["scare"]):
			return "Susto inexistente: %d" % index
	for index: int in calmed:
		if not _is_kind(events, index, ["scare", "story"]):
			return "Susto inexistente: %d" % index
	for index: int in held:
		if index in calmed:
			return "Susto nas duas listas: %d" % index
		if bool(events[index].get("forced_calm", false)):
			return "O susto da história não se segura"
	var friends := plan_friends(plan, limit)
	var greeted: Variant = report.get("greeted", [])
	if not greeted is Array:
		return "Amigos inválidos"
	for id: Variant in greeted as Array:
		if not id is String or str(id) not in friends:
			return "Amigo fora do passeio: " + str(id)
	return ""


## Amigos que estão no plano (o do caminho e o do evento de história), até o tempo `limit` (0..1) do passeio.
static func plan_friends(plan: Dictionary, limit: float = 2.0) -> Array[String]:
	var result: Array[String] = []
	for event: Dictionary in plan.get("events", []):
		if float(event.t) > limit:
			continue
		if event.kind == "friend" and str(event.id) not in result:
			result.append(str(event.id))
		elif event.kind == "story" and str(event.get("friend", "")) != "" and str(event.friend) not in result:
			result.append(str(event.friend))
	return result


## Patinhas (1 a 3): 1 + ritmo verde bom + (cheirou metade e nenhum susto sem resolver). Relatório já validado.
static func paws(plan: Dictionary, report: Dictionary, rules: Dictionary) -> int:
	var early := is_early(report)
	var limit := early_progress(report) + EARLY_MARGIN if early else 2.0
	var result := 1
	if float(report.get("green_ratio", 0.0)) >= float(rules.get("rhythm", {}).get("green_ratio_for_paw", 0.6)):
		result += 1
	var scents := 0
	var scares: Array[int] = []
	for event: Dictionary in plan.get("events", []):
		if float(event.t) > limit:
			continue
		if event.kind == "scent":
			scents += 1
		elif event.kind in ["scare", "story"]:
			scares.append(int(event.i))
	var sniffed := _ints(report.get("sniffed", []))
	var held := _ints(report.get("held", []))
	var calmed := _ints(report.get("calmed", []))
	var half := sniffed.size() * 2 >= scents and not (early and scents == 0)
	var loose := false
	for index: int in scares:
		if index not in held and index not in calmed:
			loose = true
	if half and not loose:
		result += 1
	result = mini(3, result)
	# Terminar cedo: o teto de patinhas sobe com o trecho andado (1 até 1/3, 2 até 2/3, 3 depois).
	if early:
		result = mini(result, 1 + int(floorf(early_progress(report) * 3.0)))
	return result


## Relatório de fim antecipado ("Terminar" no meio do passeio): `early: true` + `progress` (0..1 do trecho andado).
static func is_early(report: Dictionary) -> bool:
	return report.get("early", false) is bool and bool(report.get("early", false))


static func early_progress(report: Dictionary) -> float:
	return clampf(float(report.get("progress", 0.0)), 0.0, 1.0) if _is_number(report.get("progress", 0.0)) else 0.0


static func _is_number(value: Variant) -> bool:
	return value is int or value is float


## Lista de inteiros sem repetição (JSON devolve float para número: aceita 3.0).
static func _valid_indexes(value: Variant) -> bool:
	if not value is Array:
		return false
	var seen: Array[int] = []
	for entry: Variant in value as Array:
		if not _is_number(entry) or float(entry) != floorf(float(entry)) or int(entry) in seen:
			return false
		seen.append(int(entry))
	return true


static func _ints(value: Variant) -> Array[int]:
	var result: Array[int] = []
	if value is Array:
		for entry: Variant in value as Array:
			result.append(int(entry))
	return result


static func _is_kind(events: Array, index: int, kinds: Array) -> bool:
	return index >= 0 and index < events.size() and str(events[index].kind) in kinds
