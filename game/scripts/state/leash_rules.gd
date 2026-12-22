class_name LeashRules
extends RefCounted
## Regras puras do Passear junto (plano "Praça e mata", etapa 01): plano da rodada por semente,
## validação do relatório que a tela manda e patinhas. Sem estado, sem autoload.
##
## Passear junto v3 (corrida sem paradas): o passeio NUNCA para por evento comum. Plano: {seed, duration, level, speed, hit_window, events: [{i, t, kind: "obstacle"|"treat"|"scent"|"scare"|"friend"|"story"|"bone"|"power", id, fam?, need?, fast?}], story, segments}.
## Obstáculo: fam low (pula), high (pulo duplo), air (agacha) ou wide (poça comprida: pulo duplo pela largura); `fast` chega ~1,6x mais rápido.
## Achado (`scent`): brilho no chão que o Tiro pega AGACHADO ao passar (sem parar, sem bater em botão).
## Os trechos (`game.segments`) são medidos em BATIDAS (`levels[n].beat` segundos cada).
## Relatório: {elapsed, results: {"<i>": "perfect"|"good"|"miss"} (obstáculos e petiscos), dug: [i] (achados pegos),
## held: [i] (sustos e eventos de história segurados), greeted: [ids], score, max_combo, early?, progress?}.
## A pontuação é sempre recalculada aqui (`tally`): a que vem no relatório só vale se for igual.


## Folga (em fração do passeio) para eventos na borda do trecho andado.
const EARLY_MARGIN := 0.03


## Chave do período (manhã/tarde/noite) de um horário local (segundos Unix já no fuso do aparelho).
## A madrugada conta como a noite do dia anterior. `periods` = growth.json → moments.periods.
## Parâmetros do nível (1..10) do caminho: velocidade, densidade, mistura de trechos, sustos, janela e poderes.
static func level_params(rules: Dictionary, level: int) -> Dictionary:
	var table: Array = rules.get("game", {}).get("levels", [])
	if table.is_empty():
		return {}
	return (table[clampi(level, 1, table.size()) - 1] as Dictionary)


# --- Física do Tiro (a MESMA para a tela, o robô e o `validate`) ------------------------------------------------------
## Altura em "pulos" (1,0 = pico do pulo simples). Passo fixo de 1/120 s: mesma entrada, mesmo resultado.

const MOTION_STEP := 1.0 / 120.0


static func motion_new() -> Dictionary:
	# duck: 1,0 enquanto o Tiro está agachado (no chão e com o botão apertado ou dentro do mínimo); held: botão apertado;
	# min: tempo que falta do agachar mínimo de um toque curto; since: há quanto tempo está agachado.
	# buf: um toque de Pular perto do chão ficou guardado e vira pulo assim que pousar.
	return {"h": 0.0, "vy": 0.0, "air": 0, "duck": 0.0, "since": 0.0, "held": false, "min": 0.0, "buf": false}


static func gravity(game: Dictionary) -> float:
	return 8.0 / pow(float(game.get("jump_seconds", 1.0)), 2.0)


static func launch_speed(game: Dictionary) -> float:
	return gravity(game) * float(game.get("jump_seconds", 1.0)) * 0.5


static func on_ground(m: Dictionary) -> bool:
	return float(m.h) <= 0.0 and float(m.vy) <= 0.0


## Segundos até pousar (só descendo): resolve h + vy*t - g*t²/2 = 0.
static func time_to_land(m: Dictionary, game: Dictionary) -> float:
	var g := gravity(game)
	var vy := float(m.vy)
	return (vy + sqrt(vy * vy + 2.0 * g * maxf(float(m.h), 0.0))) / g


static func _launch(m: Dictionary, game: Dictionary) -> void:
	m.vy = launch_speed(game)
	m.h = 0.0001
	m.air = 0
	m.min = 0.0
	m.duck = 0.0
	m.since = 0.0
	m.buf = false


## Botão PULAR: do chão, ou o pulo duplo no ar (sempre aceito uma vez por salto). Devolve se o toque virou pulo.
## Perto de pousar (descendo, a menos de `jump_buffer` s do chão ou rente a ele) o toque fica guardado e vira pulo ao pousar,
## em vez de gastar o duplo rente ao chão ou sumir.
static func motion_tap(m: Dictionary, game: Dictionary) -> bool:
	if on_ground(m):
		_launch(m, game)
		return true
	var phys: Dictionary = game.get("physics", {})
	if float(m.vy) < 0.0 and (time_to_land(m, game) <= float(phys.get("jump_buffer", 0.13)) or float(m.h) < float(phys.get("buffer_height", 0.15))):
		m.buf = true
		return true
	if int(m.air) < 1:
		m.air = int(m.air) + 1
		m.vy = launch_speed(game) * float(game.get("physics", {}).get("double_boost", 0.85))
		return true
	return false


## Botão AGACHAR apertado: no chão o Tiro fica agachado enquanto o botão estiver apertado (e ao menos `duck_min` s);
## no ar ele desce rápido e agacha ao pousar se o botão ainda estiver apertado.
static func motion_duck(m: Dictionary, game: Dictionary) -> void:
	var phys: Dictionary = game.get("physics", {})
	m.held = true
	if on_ground(m):
		m.min = maxf(float(m.min), float(phys.get("duck_min", 0.3)))
		if float(m.duck) <= 0.0:
			m.duck = 1.0
			m.since = 0.0
	else:
		m.vy = -float(phys.get("fall_speed", 14.0))


## Botão AGACHAR solto: levanta quando o mínimo acabar.
static func motion_release(m: Dictionary) -> void:
	m.held = false


## Um passo de `dt` s. Devolve true no instante em que pousa.
static func motion_step(m: Dictionary, dt: float, game: Dictionary) -> bool:
	if float(m.min) > 0.0:
		m.min = maxf(0.0, float(m.min) - dt)
	var landed := false
	if float(m.h) > 0.0 or float(m.vy) != 0.0:
		m.vy = float(m.vy) - gravity(game) * dt
		m.h = float(m.h) + float(m.vy) * dt
		if float(m.h) <= 0.0 and float(m.vy) <= 0.0:
			m.h = 0.0
			m.vy = 0.0
			m.air = 0
			landed = true
			if bool(m.buf):
				_launch(m, game)
	var was := float(m.duck) > 0.0
	var crouch := on_ground(m) and (bool(m.held) or float(m.min) > 0.0)
	m.duck = 1.0 if crouch else 0.0
	m.since = (float(m.since) + dt if was else 0.0) if crouch else 0.0
	return landed


## Roda a janela de um evento com as ações `acts` ([{t: segundos em relação ao evento, act: "tap"|"duck"|"up"}]) e devolve o
## resumo que `grade_window` lê (altura mínima/máxima na janela, ficou agachado a janela toda?). `hw` = meia janela.
## `held`: o botão Agachar já estava apertado no começo da simulação.
static func simulate_window(acts: Array, hw: float, game: Dictionary, start: float = -2.4, held: bool = false) -> Dictionary:
	var m := motion_new()
	m.held = held
	var out := {"hmin": 99.0, "hmax": -1.0, "duck_all": true, "duck_any": false, "d_since": -1.0, "d_left": 0.0}
	var ordered := acts.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) < float(b.t))
	var next := 0
	var rel := start
	var sampled := false
	while rel <= hw + 0.00001:
		while next < ordered.size() and rel >= float(ordered[next].t) - 0.00001:
			match str(ordered[next].act):
				"duck":
					motion_duck(m, game)
				"up":
					motion_release(m)
				_:
					motion_tap(m, game)
			next += 1
		motion_step(m, MOTION_STEP, game)
		if rel >= -hw - 0.00001:
			out.hmin = minf(float(out.hmin), float(m.h))
			out.hmax = maxf(float(out.hmax), float(m.h))
			out.duck_all = bool(out.duck_all) and float(m.duck) > 0.0
			out.duck_any = bool(out.duck_any) or float(m.duck) > 0.0
			if not sampled:
				sampled = true
				out.d_since = float(m.since) if float(m.duck) > 0.0 else -1.0
			out.d_left = float(m.min) + (1.0 if bool(m.held) else 0.0)
		rel += MOTION_STEP
	return out


## Meia janela (s) de um evento: a do nível, a da poça comprida (`wide_window`) ou a do achado (`scent_window`).
static func event_hw(event: Dictionary, hw: float, game: Dictionary) -> float:
	var phys: Dictionary = game.get("physics", {})
	if str(event.get("fam", "")) == "wide":
		return float(phys.get("wide_window", 0.42))
	if str(event.kind) == "scent":
		return float(phys.get("scent_window", 0.25))
	return hw


## Nota de um evento pelas ações de TODA a rodada (`inputs` = [{t: relógio do plano, act}]), pela mesma física da tela.
## Só as ações dos últimos 2,4 s antes do evento (e o estado do botão Agachar nesse instante) entram na conta.
## `hw` = meia janela do nível (a do evento sai de `event_hw`).
static func grade_inputs(event: Dictionary, duration: float, inputs: Array, hw: float, rules: Dictionary, magnet: bool = false) -> String:
	var game: Dictionary = rules.get("game", {})
	hw = event_hw(event, hw, game)
	var t := float(event.t) * duration
	var acts: Array = []
	var held := false
	for input: Variant in inputs:
		if input is Dictionary and (input as Dictionary).has("t"):
			var rel := float((input as Dictionary).t) - t
			var act := str((input as Dictionary).get("act", "tap"))
			if rel < -2.4 and act in ["duck", "up"]:
				held = act == "duck"  # o botão já estava assim antes da janela de 2,4 s
			elif rel >= -2.4 and rel <= hw:
				acts.append({"t": rel, "act": act})
	return grade_window(event, simulate_window(acts, hw, game, -2.4, held), game.get("physics", {}), magnet)


## Nota de um obstáculo/petisco/osso/poder pelo que o Tiro fez na janela do evento (hmin/hmax = altura mínima/máxima, ducks).
## "perfect" | "good" | "miss"; "" = sem nota (osso fora de alcance, poder não pego).
static func grade_window(event: Dictionary, s: Dictionary, phys: Dictionary, magnet: bool = false) -> String:
	var kind := str(event.kind)
	var need := str(event.get("need", "jump"))
	var fam := str(event.get("fam", ""))
	var hmin := float(s.hmin)
	var hmax := float(s.hmax)
	match kind:
		"scent":
			# O achado se pega AGACHADO ao passar: basta estar agachado em algum instante da janela do achado.
			return "perfect" if bool(s.duck_any) else "miss"
		"obstacle":
			if fam == "low" or fam == "wide":
				if hmin >= float(phys.get("clear_low", 0.3)):
					return "perfect" if hmax >= float(phys.get("perfect_low", 0.85)) else "good"
			elif fam == "high":
				if hmin >= float(phys.get("clear_high", 1.0)):
					return "perfect" if hmin >= float(phys.get("perfect_high", 1.25)) else "good"
			elif bool(s.duck_all):
				return "perfect" if float(s.d_since) >= 0.1 else "good"
			return "miss"
		"treat":
			if magnet:
				return "perfect"
			if need == "jump" and hmax >= float(phys.get("treat_jump", 0.45)):
				return "perfect" if hmax >= float(phys.get("treat_jump_perfect", 0.9)) else "good"
			if need == "double" and hmax >= float(phys.get("treat_double", 1.3)):
				return "perfect" if hmax >= float(phys.get("treat_double_perfect", 1.6)) else "good"
			if need == "duck" and bool(s.duck_any):
				return "perfect" if bool(s.duck_all) else "good"
			return "miss"
		"bone":
			return "perfect" if hmax >= float(phys.get("bone_h", 1.5)) else ""
		"power":
			return "perfect" if hmax >= float(phys.get("power_h", 0.35)) else ""
	return ""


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


## Tempos ideais (segundos antes do evento) do jogador perfeito: o robô, o treino e os brilhos da tela leem daqui.
## jump = toque do pulo simples (pico no obstáculo); double_first/double_second = os dois toques do pulo duplo.
static func ideal(game: Dictionary) -> Dictionary:
	var phys: Dictionary = game.get("physics", {})
	var ideal_cfg: Dictionary = phys.get("ideal", {})
	return {"jump": float(game.get("jump_seconds", 0.85)) * 0.5, "double_first": float(ideal_cfg.get("double_first", 0.65)),
			"double_second": float(ideal_cfg.get("double_second", 0.30)), "duck_before": float(ideal_cfg.get("duck_before", 0.15)), "duck_after": float(ideal_cfg.get("duck_after", 0.08))}


## Gera o plano da rodada. `leash` = bloco `leash` do caminho; `story` = evento de história ativo
## ({id, scare, at, friend, courage, forced_calm}) ou {}. Mesma semente = mesmo plano.
## `buddy` = {id, effect, value}: `more_scents` soma achados, `early_scents` junta os achados no começo, `longer_warn`
## alarga o aviso do susto (o dobro de achados é no fim da rodada). `tutorial` não é mais usado (a ida à Praça é o treino).
## `route` e `walks` (passeios junto já feitos) escolhem o tema e liberam pulo duplo, abaixar, poderes e o osso dourado.
## Eventos: obstacle {fam low|high|air|wide, need jump|double|duck, fast?}, treat {shape, need}, bone, power {id}, scent {need duck}, scare, story, friend.
static func plan(leash: Dictionary, rules: Dictionary, seed: int, story: Dictionary = {}, friend_unlocked: bool = false, buddy: Dictionary = {}, tutorial: bool = false, route: String = "", walks: int = 0, level: int = 1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var game: Dictionary = rules.get("game", {})
	var duration := float(leash.get("duration", rules.get("duration", 40)))
	var effect := str(buddy.get("effect", ""))
	var lv: Dictionary = level_params(rules, 1 if tutorial else level)
	var warn_min := float(game.get("level_rewards", {}).get("warn_min", 0.6))
	var warn := maxf(warn_min, float(rules.get("warn_seconds", 1.0)) + float(lv.get("warn_delta", 0.0))) + (float(buddy.get("value", 0)) if effect == "longer_warn" else 0.0)
	var gate: Dictionary = game.get("unlocks", {})
	var unlocks := {"double": walks >= int(gate.get("double", 1)), "duck": walks >= int(gate.get("duck", 2)) or route in gate.get("duck_routes", []),
			"powers": walks >= int(gate.get("powers", 1)), "bone": walks >= int(gate.get("bone", 1))}
	var built := _free_events(leash, rules, game, rng, duration, story, friend_unlocked, buddy, warn, route, unlocks, lv)
	var events: Array = built.events
	var segments: Array = built.segments
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) < float(b.t))
	for i in events.size():
		events[i]["i"] = i
		events[i]["t"] = snappedf(float(events[i].t), 0.001)
	var result := {"seed": seed, "duration": int(duration), "events": events, "story": story.duplicate(true), "segments": segments, "unlocks": unlocks,
			"level": 1 if tutorial else clampi(level, 1, int(game.get("level_rewards", {}).get("max", 10))), "final_at": float(game.get("final_from", 0.8)),
			"beat": float(lv.get("beat", 0.6))}
	var speeds: Dictionary = game.get("route_speed", {})
	var base_speed: Array = (speeds[route] as Array).duplicate() if speeds.has(route) else (game.get("speed", [1.0, 1.35]) as Array).duplicate()
	if leash.has("speed"):  # o primeiro passeio da Praça é mais lento que o normal da rota
		base_speed = (leash.speed as Array).duplicate()
	var speed_mult := float(lv.get("speed", 1.0))
	result["speed"] = [float(base_speed[0]) * speed_mult, float(base_speed[1]) * speed_mult]
	result["hit_window"] = float(lv.get("hit_window", game.get("physics", {}).get("hit_window", 0.18)))
	if not buddy.is_empty():
		result["buddy"] = buddy.duplicate(true)
	if warn != float(rules.get("warn_seconds", 1.0)):
		result["warn_seconds"] = warn
	return result


## Eventos de uma rodada comum: história e amigo fixos, depois os sustos e, nos vãos, os trechos (padrões à mão em batidas);
## os achados entram como trechos com cota (a quantidade do caminho é garantida e espalhada pela rodada).
static func _free_events(leash: Dictionary, rules: Dictionary, game: Dictionary, rng: RandomNumberGenerator, duration: float, story: Dictionary, friend_unlocked: bool, buddy: Dictionary, warn: float, route: String, unlocks: Dictionary, lv: Dictionary = {}) -> Dictionary:
	var friend: String = str(leash.get("friend", "")) if friend_unlocked else ""
	# O parceiro já vai junto: o amigo do caminho que for ele não aparece de novo para cumprimentar.
	if not buddy.is_empty() and friend == str(buddy.get("id", "")):
		friend = ""
	# A história com o mesmo amigo da rota já apresenta esse amigo: não duplica o cumprimento.
	if not story.is_empty() and str(story.get("friend", "")) == friend:
		friend = ""
	var reserve: Dictionary = game.get("reserve", {})
	var zones_cfg: Dictionary = game.get("zones", {})
	var tight := float(lv.get("gap", 1.0))  # níveis altos apertam o espaço entre sustos (sem tirar o tempo de segurar)
	var extra_warn := maxf(0.0, warn - float(rules.get("warn_seconds", 1.0)))
	var gap_scare := float(reserve.get("scare", 3.2)) * (0.6 + 0.4 * tight) + extra_warn
	var placed: Array[float] = []  # horários (s) de susto/história/amigo já postos
	var events: Array = []
	var scare_ids: Array = leash.get("scares", [])
	var scare_range: Array = rules.get("scare_range", [0.25, 0.8])
	var scent_range: Array = rules.get("scent_range", [0.12, 0.9])
	var scent_count := int(leash.get("scents", 0))
	var scent_to := float(scent_range[1])
	var effect := str(buddy.get("effect", ""))
	if effect == "more_scents":
		scent_count += int(buddy.get("value", 0))
	elif effect == "early_scents":
		scent_to = maxf(float(scent_range[0]) + 0.3, scent_to - float(buddy.get("value", 0)))
	if not story.is_empty():
		var story_t := float(story.get("at", 0.45))
		placed.append(story_t * duration)
		events.append({"t": story_t, "kind": "story", "id": str(story.get("id", "")), "scare": str(story.get("scare", "")),
				"friend": str(story.get("friend", "")), "forced_calm": bool(story.get("forced_calm", false))})
	var scare_count := int(leash.get("scare_count", 0)) + int(lv.get("extra_scares", 0)) if not scare_ids.is_empty() else 0
	if not story.is_empty():
		scare_count = maxi(0, scare_count - 1)
	for n in scare_count:
		var s := _place(rng, placed, float(scare_range[0]) * duration, float(scare_range[1]) * duration, gap_scare)
		if s >= 0.0:
			events.append({"t": s / duration, "kind": "scare", "id": str(scare_ids[rng.randi() % scare_ids.size()])})
	# Espaços que os trechos respeitam: o susto avisa antes e segura depois, o amigo anda sozinho.
	var zones: Array = []
	var hold := float(rules.get("hold_seconds", 0.7))
	for event: Dictionary in events:
		var s := float(event.t) * duration
		match str(event.kind):
			"scare", "story":
				zones.append([s - (warn + float(zones_cfg.get("scare_before_extra", 0.1))), s + hold + float(zones_cfg.get("scare_after_extra", 0.2))])
	zones.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	# Horários-alvo dos achados: espalhados de ponta a ponta do trecho permitido.
	var finds: Array = []
	var target_to := scent_to - (0.15 if effect == "early_scents" else 0.0)  # folga: um susto no caminho atrasa o trecho
	for n in scent_count:
		finds.append(lerpf(float(scent_range[0]) * duration, target_to * duration, (float(n) + 0.5) / float(scent_count)) + rng.randf_range(-0.03, 0.03) * duration)
	var chain := _chain_segments(rules, game, rng, duration, route, unlocks, zones, lv, leash.get("force", []), finds, scent_to * duration)
	events.append_array(chain.events)
	# O amigo passa no maior vão livre do meio da rodada (nunca em cima de um susto).
	if friend != "":
		var friend_s := _widest_gap(events, zones, duration, float(rules.get("friend_at", 0.6)) * duration - 0.2 * duration, float(rules.get("friend_at", 0.6)) * duration + 0.2 * duration)
		events.append({"t": friend_s / duration, "kind": "friend", "id": friend})
	return {"events": events, "segments": chain.segments}


## Encadeia os trechos de `game.segments` entre os espaços reservados em ondas (fácil, médio, difícil, respiro; recomeça mais
## alto), poderes nos vãos e, nos últimos 20% ("Reta final!"), só trechos 2 até o teto do nível. Trechos de achado entram
## quando a cota pede; o que não coube vira um `find_solo` no maior vão livre. `forced` = ids de trechos que abrem a rodada.
static func _chain_segments(rules: Dictionary, game: Dictionary, rng: RandomNumberGenerator, duration: float, route: String, unlocks: Dictionary, zones: Array, lv: Dictionary = {}, forced: Array = [], finds: Array = [], finds_to: float = 9999.0) -> Dictionary:
	var themes: Dictionary = game.get("themes", {})
	var theme: Dictionary = themes.get(route, themes.get("park_loop", {"low": ["puddle"], "high": ["bench"], "air": ["butterflies"]}))
	var catalog: Array = game.get("segments", [])
	var beat := float(lv.get("beat", 0.6))
	var limit := duration - float(game.get("tail", 3.2))
	var cursor := float(game.get("warmup", 2.6))
	var gap_beats: Array = lv.get("gap_beats", [1.5, 2.0])
	var level_cap := int(lv.get("max_difficulty", 3))
	var hard_chain := bool(lv.get("hard_chain", false))
	var power_chance := float(lv.get("power_chance", 0.4))
	var final_from := float(game.get("final_from", 0.8))
	var events: Array = []
	var spans: Array = []
	var power_ids: Array = []
	if bool(unlocks.get("powers", false)):
		power_ids = ["magnet", "bandana", "turbo"]
		for i in range(power_ids.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var swap: Variant = power_ids[i]
			power_ids[i] = power_ids[j]
			power_ids[j] = swap
	var powers_left := mini(int(lv.get("powers_max", 2)), power_ids.size())
	var powers_start := powers_left
	var bone_used := false
	var last_id := ""
	var forced_at := 0
	var find_left: Array = finds.duplicate()
	find_left.sort()
	var wave := 0
	var step := 0  # 0 fácil, 1 médio, 2 difícil, 3 respiro
	var guard := 0
	var last_seg_end := -1.0
	var tightened := false
	var rest: Dictionary = game.get("rest_after", {})
	var rest_mult := float(lv.get("rest", 1.0))
	var last_at := {}  # última ação de cada tipo ("jump", "double", "duck") -> segundo do evento
	while cursor < limit and guard < 120:
		guard += 1
		# Dentro de um espaço reservado: pula para o fim dele; senão, só cabe o que termina antes do próximo.
		var next_start := 9999.0
		var moved := false
		for zone: Array in zones:
			if cursor >= float(zone[0]) and cursor < float(zone[1]):
				cursor = float(zone[1])
				last_at["scare"] = cursor  # soltar o Segurar e só então pular
				moved = true
				break
			if float(zone[0]) > cursor:
				next_start = minf(next_start, float(zone[0]))
		if moved:
			continue
		var frac := cursor / duration
		var in_final := frac >= final_from
		var want_find := not find_left.is_empty() and cursor >= float(find_left[0]) - 1.0 and forced_at >= forced.size()
		var want_d := 1
		var min_d := 1
		if in_final:
			want_d = level_cap
			min_d = mini(2, level_cap)
		elif step < 3:
			want_d = clampi([1, 2, 3][step] + (1 if wave > 0 and step < 2 else 0), 1, level_cap)
		var pool: Array = []
		var weights: Array[float] = []
		for seg: Dictionary in catalog:
			var is_find := bool(seg.get("find", false))
			if is_find != want_find or (str(seg.id) == last_id and not is_find):
				continue
			var ok := true
			for need: String in seg.get("needs", []):
				if not bool(unlocks.get(need, false)):
					ok = false
			if str(seg.id).begins_with("bone") and (bone_used or frac < 0.4):
				ok = false
			var last_dt := 0.0
			for item: Dictionary in seg.items:
				last_dt = maxf(last_dt, float(item.dt) * beat)
			var seg_start := maxf(cursor, _ready_at(_item_need((seg.items as Array)[0]), last_at, rest, rest_mult))
			if seg_start + last_dt > limit or seg_start + last_dt + float(game.get("zone_trail", 0.9)) > next_start:
				ok = false
			var weight := 1.0
			if not is_find:
				var rest_step := step == 3 and not in_final
				if bool(seg.get("rest", false)) != rest_step:
					ok = false
				if not rest_step:
					if int(seg.difficulty) > level_cap or int(seg.difficulty) < min_d or int(seg.difficulty) > want_d:
						ok = false
					weight = (1.0 + (3.0 if int(seg.difficulty) == want_d else 0.0)) * (1.0 + float(lv.get("pack", 0.0)) * float((seg.items as Array).size() - 1) * 1.5)
					if str(seg.id).begins_with("bone"):
						weight *= 3.0  # o osso dourado é raro, mas tem que aparecer
			if ok:
				pool.append(seg)
				weights.append(weight)
		if forced_at < forced.size():
			pool.clear()
			weights.clear()
			for seg: Dictionary in catalog:
				if str(seg.id) == str(forced[forced_at]) and cursor + float(seg.length) * beat <= limit and cursor + float(seg.length) * beat <= next_start:
					pool.append(seg)
					weights.append(1.0)
		if pool.is_empty():
			# Nenhum trecho cabe antes do próximo espaço: anda até lá (ou acaba).
			if step == 3 and not in_final and not want_find:
				step = 0  # nenhum respiro coube: recomeça a onda
				wave += 1
				continue
			if next_start >= 9000.0:
				break
			if last_seg_end > 0.0 and not tightened and last_seg_end + beat < cursor - 0.01:
				cursor = last_seg_end + beat  # o vão de antes encolhe: nada de ficar sem fazer nada antes do susto
				tightened = true
				continue
			cursor = next_start + 0.01
			continue
		var total := 0.0
		for w in weights:
			total += w
		var pick := rng.randf() * total
		var chosen: Dictionary = pool[0]
		for i in pool.size():
			pick -= weights[i]
			if pick <= 0.0:
				chosen = pool[i]
				break
		last_id = str(chosen.id)
		if forced_at < forced.size() and last_id == str(forced[forced_at]):
			forced_at += 1
		elif want_find:
			find_left.remove_at(0)
		elif not in_final:
			step += 1
			if step >= 4 or (step == 3 and hard_chain and rng.randf() < 0.5):
				step = 0
				wave += 1
		if last_id.begins_with("bone"):
			bone_used = true
		# O Tiro precisa pousar (ou levantar) antes da próxima ação: quanto, depende da ação de antes e da que vem.
		cursor = maxf(cursor, _ready_at(_item_need((chosen.items as Array)[0]), last_at, rest, rest_mult))
		for item: Dictionary in chosen.items:
			var t := (cursor + float(item.dt) * beat) / duration
			match str(item.kind):
				"obstacle":
					var fam := str(item.fam)
					var fast := bool(item.get("fast", false))
					var ids: Array = theme.get("fast_" + fam if fast and theme.has("fast_" + fam) else fam, ["puddle"])
					var event := {"t": t, "kind": "obstacle", "id": str(ids[rng.randi() % ids.size()]), "fam": fam,
							"need": "jump" if fam == "low" else ("duck" if fam == "air" else "double")}
					if fast:
						event["fast"] = true
					events.append(event)
				"treat":
					events.append({"t": t, "kind": "treat", "id": "treats", "shape": str(item.shape), "need": str(item.need)})
				"bone":
					events.append({"t": t, "kind": "bone", "id": "bone_gold", "need": "double"})
				"scent":
					events.append({"t": t, "kind": "scent", "id": "scent", "need": "duck"})
		for item: Dictionary in chosen.items:
			last_at[_item_need(item)] = cursor + float(item.dt) * beat
		var seg_end := cursor + float(chosen.length) * beat
		last_seg_end = seg_end
		tightened = false
		spans.append([cursor / duration, seg_end / duration])
		cursor = seg_end + rng.randf_range(float(gap_beats[0]), float(gap_beats[1])) * beat
		# Um poder flutuando no vão depois do trecho (um bom pedaço depois do começo).
		if powers_left > 0 and not want_find and (rng.randf() < power_chance or (frac > 0.45 and powers_left == powers_start)):
			var at := seg_end + 0.5
			var clear := at + 0.9 < limit
			for zone: Array in zones:
				if at > float(zone[0]) - 0.9 and at < float(zone[1]) + 0.9:
					clear = false
			if clear:
				events.append({"t": at / duration, "kind": "power", "id": str(power_ids[power_ids.size() - powers_left]), "need": "jump"})
				powers_left -= 1
				cursor = maxf(cursor, seg_end + 1.5)
	# Cota que não coube nos trechos: um achado sozinho no maior vão livre da rodada.
	for n in find_left.size():
		var spot := _widest_gap(events, zones, duration, float(game.get("warmup", 2.6)), minf(limit, finds_to))
		events.append({"t": spot / duration, "kind": "scent", "id": "scent", "need": "duck"})
	return {"events": events, "segments": spans}


## Ação que um item de trecho pede: "jump", "double" ou "duck".
static func _item_need(item: Dictionary) -> String:
	match str(item.kind):
		"obstacle":
			return {"low": "jump", "air": "duck"}.get(str(item.fam), "double")
		"scent":
			return "duck"
		"bone":
			return "double"
	return str(item.get("need", "jump"))


## Primeiro segundo em que dá para fazer a ação `need` com folga, pelo que veio antes (`game.rest_after[antes][depois]`).
static func _ready_at(need: String, last_at: Dictionary, rest: Dictionary, mult: float) -> float:
	var ready := 0.0
	for before: String in last_at:
		ready = maxf(ready, float(last_at[before]) + float((rest.get(before, {}) as Dictionary).get(need, 1.0)) * mult)
	return ready


## Meio do maior vão (s) entre as ações já postas e os espaços reservados, de `from` a `to` (nunca dentro de um espaço reservado).
static func _widest_gap(events: Array, zones: Array, duration: float, from: float, to: float) -> float:
	var marks: Array[float] = [from, to]
	for event: Dictionary in events:
		if str(event.kind) in ["obstacle", "treat", "scent", "bone"]:
			marks.append(float(event.t) * duration)
	for zone: Array in zones:
		marks.append(float(zone[0]))
		marks.append(float(zone[1]))
	marks.sort()
	var best := (from + to) * 0.5
	var best_width := -1.0
	for n in range(marks.size() - 1):
		var width := marks[n + 1] - marks[n]
		var middle := (marks[n] + marks[n + 1]) * 0.5
		var inside := false
		for zone: Array in zones:
			if middle > float(zone[0]) and middle < float(zone[1]):
				inside = true
		if not inside and width > best_width and middle > from and middle < to:
			best_width = width
			best = middle
	return best


## Um horário em [from, to] (segundos) a pelo menos `gap` de todos os já postos; -1 se não coube. Registra o horário em `placed`.
static func _place(rng: RandomNumberGenerator, placed: Array[float], from: float, to: float, gap: float) -> float:
	for attempt in 80:
		var s := snappedf(lerpf(from, to, rng.randf()), 0.01)
		var fits := true
		for other in placed:
			if absf(other - s) < gap:
				fits = false
				break
		if fits:
			placed.append(s)
			return s
	return -1.0


## Tipos de evento que têm nota em `results` (obstáculo, petisco, osso) e os que podem ser salvos pela bandana (`shield`).
const GRADED := ["obstacle", "treat", "bone"]
const SHIELDABLE := ["obstacle", "treat", "scare", "story"]


## Confere o relatório contra o plano. "" = válido; senão o motivo. Não olha o relógio (isso é do GameState).
## `tutorial`: relatório incompleto é aceito (o primeiro passeio não falha), mas índices ainda precisam existir.
static func validate(plan: Dictionary, report: Dictionary, rules: Dictionary, tutorial: bool = false) -> String:
	if plan.has("course"):
		return LeashCourse.validate(plan, report, rules, tutorial)
	var events: Array = plan.get("events", [])
	var early := is_early(report)
	if early and tutorial:
		return "O primeiro passeio não termina antes"
	if not tutorial:
		for key: String in ["elapsed", "results", "dug", "held", "powers", "greeted", "score", "max_combo"]:
			if not report.has(key):
				return "Relatório incompleto: " + key
	if not tutorial and (not report.has("level") or not _is_number(report.level) or int(report.level) != int(plan.get("level", 1))):
		return "Nível do passeio não confere"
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
			var shortfall := float(plan.get("duration", rules.get("duration", 40))) * early_progress(report) * float(rules.get("early", {}).get("slack", 0.9)) - 1.0
			if float(report.elapsed) < shortfall:
				return "Tempo menor que o trecho andado"
		elif not tutorial and float(report.elapsed) < float(rules.get("min_seconds", 25)):
			return "Passeio curto demais"
	var results: Variant = report.get("results", {})
	if not results is Dictionary:
		return "Resultados inválidos"
	var shields := 0
	for key: Variant in (results as Dictionary).keys():
		var text := str(key)
		if not text.is_valid_int():
			return "Resultado com índice inválido: " + text
		var index := int(text)
		var grade := str((results as Dictionary)[key])
		if grade == "shield":
			if not _is_kind(events, index, SHIELDABLE):
				return "Bandana em evento que não vale: %d" % index
			shields += 1
		elif not _is_kind(events, index, GRADED):
			return "Evento sem nota: %d" % index
		elif grade not in ["perfect", "good", "miss"] or (str(events[index].kind) == "bone" and grade == "miss"):
			return "Resultado desconhecido: %d" % index
		if early and float(events[index].t) > limit:
			return "Evento fora do trecho andado: %d" % index
	for key: String in ["dug", "held", "powers"]:
		if not _valid_indexes(report.get(key, [])):
			return "Lista de eventos inválida"
	var dug := _ints(report.get("dug", []))
	var held := _ints(report.get("held", []))
	var powers := _ints(report.get("powers", []))
	for index: int in dug:
		if not _is_kind(events, index, ["scent"]):
			return "Achado inexistente: %d" % index
		if early and float(events[index].t) > limit:
			return "Evento fora do trecho andado: %d" % index
	for index: int in held:
		if not _is_kind(events, index, ["scare", "story"]):
			return "Susto inexistente: %d" % index
		if early and float(events[index].t) > limit:
			return "Evento fora do trecho andado: %d" % index
	var bandanas := 0
	for index: int in powers:
		if not _is_kind(events, index, ["power"]):
			return "Poder inexistente: %d" % index
		if early and float(events[index].t) > limit:
			return "Evento fora do trecho andado: %d" % index
		if str(events[index].id) == "bandana":
			bandanas += 1
	if shields > bandanas:
		return "Mais bandanas usadas do que pegas"
	var friends := plan_friends(plan, limit)
	var greeted: Variant = report.get("greeted", [])
	if not greeted is Array:
		return "Amigos inválidos"
	for id: Variant in greeted as Array:
		if not id is String or str(id) not in friends:
			return "Amigo fora do passeio: " + str(id)
	if report.has("inputs"):
		var reason := _check_inputs(plan, report, rules, limit)
		if reason != "":
			return reason
	if not tutorial:
		if not _is_number(report.score) or not _is_number(report.max_combo):
			return "Pontuação inválida"
		var total := tally(plan, report, rules, limit)
		if int(report.score) != int(total.score) or int(report.max_combo) != int(total.max_combo):
			return "Pontuação não confere com o passeio"
	return ""


## Os toques gravados na tela têm que explicar as notas: obstáculos altos/baixos no alto e petiscos só valem se a física
## com esses toques os alcança (obstáculo baixo pode vir da bandana ou do modo empolgado; sem toques gravados, nada a conferir).
static func _check_inputs(plan: Dictionary, report: Dictionary, rules: Dictionary, limit: float) -> String:
	var inputs: Variant = report.get("inputs", [])
	if not inputs is Array or (inputs as Array).size() > 400:
		return "Toques inválidos"
	for input: Variant in inputs as Array:
		if not input is Dictionary or not _is_number((input as Dictionary).get("t", null)) or str((input as Dictionary).get("act", "")) not in ["tap", "duck", "up"]:
			return "Toques inválidos"
	var duration := float(plan.get("duration", rules.get("duration", 40)))
	var hw := float(plan.get("hit_window", rules.get("game", {}).get("physics", {}).get("hit_window", 0.2)))
	var has_power := not _ints(report.get("powers", [])).is_empty()
	var results: Dictionary = report.get("results", {}) if report.get("results", {}) is Dictionary else {}
	for key: Variant in results.keys():
		var grade := str(results[key])
		if grade not in ["perfect", "good"]:
			continue
		var event: Dictionary = (plan.events as Array)[int(str(key))]
		var kind := str(event.kind)
		if kind == "obstacle" and str(event.get("fam", "low")) == "low":
			continue
		if (kind == "treat" and has_power) or kind not in ["obstacle", "treat"]:
			continue
		if float(event.t) > limit:
			continue
		if grade_inputs(event, duration, inputs as Array, hw, rules) == "miss":
			return "Os toques não explicam o resultado: %s" % str(key)
	# Achado pego: o Tiro tem que ter estado agachado na janela dele.
	for index: int in _ints(report.get("dug", [])):
		var scent: Dictionary = (plan.events as Array)[index]
		if float(scent.t) <= limit and grade_inputs(scent, duration, inputs as Array, hw, rules) == "miss":
			return "Os toques não explicam o achado: %d" % index
	return ""



## Estado de pontuação de uma "linha do tempo" (a real ou a perfeita): combo, modo empolgado e acertos no ×máximo.
static func _new_run() -> Dictionary:
	return {"score": 0, "streak": 0, "max_streak": 0, "until": -1.0, "at_max": 0, "forgiven": 0, "forgiven_scare": 0}


static func _mult(run: Dictionary, game: Dictionary) -> int:
	return 1 + mini(maxi(1, int(game.get("mult_max", 4))) - 1, int(run.streak) / maxi(1, int(game.get("mult_every", 3))))


static func _hit(run: Dictionary, game: Dictionary, base: int, now: float) -> void:
	var mult := _mult(run, game)
	var powers: Dictionary = game.get("powers", {})
	var excited := float(powers.get("excited_mult", 2.0)) if now <= float(run.until) else 1.0
	run.score = int(run.score) + roundi(float(base) * mult * excited)
	if mult >= int(game.get("mult_max", 4)):
		run.at_max = int(run.at_max) + 1
		if int(run.at_max) >= int(powers.get("combo_hits", 6)):
			run.until = maxf(float(run.until), now + float(powers.get("excited_seconds", 4.0)))
			run.at_max = 0
	run.streak = int(run.streak) + 1
	run.max_streak = maxi(int(run.max_streak), int(run.streak))


static func _miss(run: Dictionary, forgive: int = 0) -> void:
	# Ajuda do Bolota (♥♥): os primeiros `forgive` erros do passeio não quebram o combo (o ponto do erro continua perdido).
	if int(run.forgiven) < forgive:
		run.forgiven = int(run.forgiven) + 1
		return
	run.streak = 0
	run.at_max = 0


## Pontuação do relatório, recalculada do plano: {score, max_score, max_combo, excited_until}. Só conta os eventos até `limit` (0..1).
## Acertar sobe o combo (×1 a ×4, de 3 em 3 acertos); errar zera; bandana (`shield`) e osso perdido não mexem no combo.
## Empolgado (petisco turbo, ou 6 acertos no ×4) dobra os pontos por `powers.excited_seconds`. O teto assume tudo perfeito.
static func tally(plan: Dictionary, report: Dictionary, rules: Dictionary, limit: float = 2.0) -> Dictionary:
	if plan.has("course"):
		return LeashCourse.tally(plan, report, rules, limit)
	var game: Dictionary = rules.get("game", {})
	var points: Dictionary = game.get("points", {})
	var powers_cfg: Dictionary = game.get("powers", {})
	var hard_mult := float(points.get("hard_mult", 1.0))
	# Ajudas dos amigos de ♥♥ gravadas no plano ao começar (a MESMA conta vale na tela, aqui e no `validate`).
	var aids: Dictionary = plan.get("aids", {}) if plan.get("aids", {}) is Dictionary else {}
	var treat_mult := float(aids.get("treat_mult", 1.0))
	var forgive := int(aids.get("forgive", 0))
	var forgive_scare := int(aids.get("forgive_scare", 0))  # Nuvem (♥♥): um susto não segurado por passeio não quebra o combo
	var results: Dictionary = report.get("results", {}) if report.get("results", {}) is Dictionary else {}
	var dug := _ints(report.get("dug", []))
	var held := _ints(report.get("held", []))
	var picked := _ints(report.get("powers", []))
	var duration := float(plan.get("duration", rules.get("duration", 40)))
	var run := _new_run()
	var best := _new_run()
	for event: Dictionary in plan.get("events", []):
		if float(event.t) > limit:
			continue
		var kind := str(event.kind)
		if kind == "friend":
			continue
		var index := int(event.i)
		var now := float(event.t) * duration
		if kind == "power":
			if str(event.id) == "turbo":
				best.until = maxf(float(best.until), now + float(powers_cfg.get("excited_seconds", 4.0)))
				if index in picked:
					run.until = maxf(float(run.until), now + float(powers_cfg.get("excited_seconds", 4.0)))
			continue
		var factor := hard_mult if str(event.get("need", "jump")) in ["double", "duck"] else 1.0
		var base_perfect := 0
		var base_got := 0
		var outcome := "skip"  # hit | miss | skip
		match kind:
			"obstacle", "treat":
				var pair: Array = points.get(kind, [10, 6])
				var scale := factor * (treat_mult if kind == "treat" else 1.0)
				base_perfect = roundi(float(pair[0]) * scale)
				var result := str(results.get(str(index), results.get(index, "miss")))
				if result == "shield":
					outcome = "skip"
				else:
					outcome = "hit" if result in ["perfect", "good"] else "miss"
					base_got = base_perfect if result == "perfect" else (roundi(float(pair[1]) * scale) if result == "good" else 0)
			"bone":
				base_perfect = int(points.get("bone", 40))
				var result := str(results.get(str(index), results.get(index, "")))
				if result in ["perfect", "good"]:
					outcome = "hit"
					base_got = base_perfect
			"scent":
				base_perfect = int(points.get("scent", 8))
				if index in dug:
					outcome = "hit"
					base_got = base_perfect
			"scare", "story":
				base_perfect = int(points.get(kind, 10))
				if str(results.get(str(index), "")) == "shield":
					outcome = "skip"
				else:
					outcome = "hit" if index in held else "miss"
					base_got = base_perfect if outcome == "hit" else 0
		# O teto: tudo perfeito, com o próprio combo.
		_hit(best, game, base_perfect, now)
		match outcome:
			"hit":
				_hit(run, game, base_got, now)
			"miss":
				if kind == "scare" and int(run.forgiven_scare) < forgive_scare:
					run.forgiven_scare = int(run.forgiven_scare) + 1
				else:
					_miss(run, forgive)
	return {"score": int(run.score), "max_score": int(best.score), "max_combo": int(run.max_streak), "excited_until": float(run.until), "streak": int(run.streak), "mult": _mult(run, game)}


## Relatório pronto para um jogador "perfeito" (`perfect`), que só segura a história (`story`) ou que não aperta nada (`none`).
## Serve ao DEV, ao robô e aos testes; `early` (0..1) corta no trecho andado.
static func report_for(plan: Dictionary, rules: Dictionary, mode: String = "perfect", elapsed: float = -1.0, early: float = -1.0) -> Dictionary:
	if plan.has("course"):
		return LeashCourse.report_for(plan, rules, mode, elapsed, early)
	var limit := early + EARLY_MARGIN if early >= 0.0 else 2.0
	var results := {}
	var dug: Array = []
	var held: Array = []
	var powers: Array = []
	for event: Dictionary in plan.get("events", []):
		if float(event.t) > limit:
			continue
		var i := int(event.i)
		match str(event.kind):
			"obstacle", "treat", "bone":
				if mode in ["perfect", "no_story"]:
					results[str(i)] = "perfect"
			"power":
				if mode in ["perfect", "no_story"]:
					powers.append(i)
			"scent":
				if mode in ["perfect", "no_story"]:
					dug.append(i)
			"scare":
				if mode in ["perfect", "no_story"]:
					held.append(i)
			"story":
				if mode in ["perfect", "story"]:
					held.append(i)
	var greeted: Array = []
	if mode in ["perfect", "no_story"]:
		for id: String in plan_friends(plan, limit):
			greeted.append(id)
	var report := {"elapsed": elapsed if elapsed >= 0.0 else float(plan.get("duration", rules.get("duration", 40))) + 2.0,
			"results": results, "dug": dug, "held": held, "powers": powers, "greeted": greeted, "level": int(plan.get("level", 1))}
	if early >= 0.0:
		report["early"] = true
		report["progress"] = early
	var total := tally(plan, report, rules, limit)
	report["score"] = total.score
	report["max_combo"] = total.max_combo
	return report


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


## Patinhas (1 a 3) pela fração da pontuação possível (`game.paws`: 45% = 2, 75% = 3). Quem não aperta nada leva 1.
## Relatório já validado.
static func paws(plan: Dictionary, report: Dictionary, rules: Dictionary) -> int:
	if plan.has("course"):
		return LeashCourse.paws(plan, report, rules)
	var early := is_early(report)
	var limit := early_progress(report) + EARLY_MARGIN if early else 2.0
	var total := tally(plan, report, rules, limit)
	var result := 1
	if int(total.max_score) > 0:
		var fraction := float(total.score) / float(total.max_score)
		var thresholds: Array = rules.get("game", {}).get("paws", [0.45, 0.75])
		for threshold: Variant in thresholds:
			if fraction >= float(threshold) - 0.0001:
				result += 1
	result = mini(3, result)
	# Terminar cedo: o teto de patinhas sobe com o trecho andado (1 até 1/3, 2 até 2/3, 3 depois).
	if early:
		result = mini(result, 1 + int(floorf(early_progress(report) * 3.0)))
	return result


## Fração da pontuação possível (0..1) do relatório, para o bônus de moedas e a barra das patinhas.
static func score_fraction(plan: Dictionary, report: Dictionary, rules: Dictionary) -> float:
	if plan.has("course"):
		return LeashCourse.score_fraction(plan, report, rules)
	var early := is_early(report)
	var total := tally(plan, report, rules, early_progress(report) + EARLY_MARGIN if early else 2.0)
	return clampf(float(total.score) / float(total.max_score), 0.0, 1.0) if int(total.max_score) > 0 else 0.0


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
