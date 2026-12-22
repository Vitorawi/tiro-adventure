class_name LeashCourse
extends RefCounted
## Motor puro do Passear junto de plataforma (plano "passeio_plataforma", etapa A): plano por semente, mundo em unidades
## (`u`, y para cima), corrida em passo fixo de 1/60 (`Run`) e o contrato de relatório com o `GameState`.
## Conteúdo e números em `data/leash_course.json`. Sem estado, sem tela; a tela e o robô usam a MESMA `Run`.
##
## O `x` do Tiro depende só do relógio (`x_at`): nada para o mundo, então obstáculos móveis e balsas são função de `t`.

const STEP := 1.0 / 60.0
## Folga (u) dos pés nas bordas de chão e plataforma.
const FEET := 10.0
## Sobe sozinho um degrau até esta altura (u).
const CLIMB := 16.0

const EVENT_KINDS := ["scent", "scare", "story", "friend", "bone"]


static func data() -> Dictionary:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Database").get("leash_course") as Dictionary


## O passeio desta rota é um percurso de plataforma?
static func has_route(route: String) -> bool:
	var d := data()
	return bool(d.get("enabled", true)) and d.get("routes", {}).has(route)


static func chunk_def(id: String, d: Dictionary = {}) -> Dictionary:
	if d.is_empty():
		d = data()
	for chunk: Dictionary in d.get("chunks", []):
		if str(chunk.id) == id:
			return chunk
	return {}


static func level_cfg(level: int, d: Dictionary) -> Dictionary:
	var table: Array = d.get("levels", [])
	return table[clampi(level, 1, table.size()) - 1] if not table.is_empty() else {"speed": 1.0, "max_d": 3, "hard": 0.0, "scares": 1}


# --- Plano ------------------------------------------------------------------------------------------------------------

## Plano de uma rodada. `friend` = id do amigo do caminho já conhecido ("" = nenhum); `buddy` = {id, effect, value}.
## Mesmas chaves que `LeashRules.plan` mais `course: {route, chunks: [{id, x, tile, speed}], length, seconds, friend, powers}`.
static func plan(route: String, leash_block: Dictionary, seed: int, level: int = 1, story: Dictionary = {}, friend: String = "", buddy: Dictionary = {}, walks: int = 0) -> Dictionary:
	var d := data()
	var cfg: Dictionary = d.routes[route]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	level = clampi(level, 1, (d.levels as Array).size())
	var first := leash_block.has("force")
	if not buddy.is_empty() and friend == str(buddy.get("id", "")):
		friend = ""
	if not story.is_empty() and str(story.get("friend", "")) == friend:
		friend = ""
	var ids: Array[String] = []
	if first:
		level = 1
		friend = ""
		for id: String in cfg.first:
			ids.append(id)
	else:
		ids = _compose(d, cfg, leash_block, rng, level, story, friend, buddy)
	var powers: Array = []
	if not first and walks >= 2:
		powers = _place_powers(d, ids, rng, int(cfg.get("powers", 2)))
	var result := plan_from_ids(route, ids, level, {"seed": seed, "story": story, "friend": friend, "buddy": buddy, "powers": powers, "pace": 0.92 if first else 1.0})
	(result.unlocks as Dictionary)["powers"] = walks >= 2
	return result


## Plano de uma lista fixa de trechos (a 1ª vez, os testes e as capturas). `opts`: {seed, story, friend, buddy, powers,
## pace (ritmo), frac (usa esta fração da rodada para a velocidade de TODOS os trechos)}.
static func plan_from_ids(route: String, ids: Array, level: int = 1, opts: Dictionary = {}) -> Dictionary:
	var d := data()
	var cfg: Dictionary = d.routes[route]
	level = clampi(level, 1, (d.levels as Array).size())
	var lv := level_cfg(level, d)
	var base: Array = cfg.speed
	var pace := float(opts.get("pace", 1.0))
	var total := float(cfg.seconds)
	var tile: Dictionary = d.tile
	var chunks: Array = []
	var x := 0.0
	var t := 0.0
	var starts: Array = []
	for id: String in ids:
		var def := chunk_def(id, d)
		var frac := float(opts.get("frac", clampf(t / total, 0.0, 1.0)))
		var speed := lerpf(float(base[0]), float(base[1]), frac) * float(lv.speed) * pace
		var width := float(tile.w) * pow(speed / float(base[0]), float(tile.speed_exp))
		chunks.append({"id": id, "x": snappedf(x, 0.001), "tile": snappedf(width, 0.001), "speed": snappedf(speed, 0.001)})
		starts.append(t)
		t += float(def.w) * snappedf(width, 0.001) / snappedf(speed, 0.001)
		x = snappedf(x, 0.001) + float(def.w) * snappedf(width, 0.001)
	var buddy: Dictionary = opts.get("buddy", {})
	var story: Dictionary = opts.get("story", {})
	var segments: Array = []
	for i in chunks.size():
		var end: float = float(starts[i + 1]) if i + 1 < chunks.size() else t
		segments.append([float(starts[i]) / t, end / t])
	var course := {"route": route, "chunks": chunks, "length": snappedf(x, 0.001), "seconds": snappedf(t, 0.001),
			"friend": str(opts.get("friend", "")), "powers": (opts.get("powers", []) as Array).duplicate(true)}
	var result := {"seed": int(opts.get("seed", 0)), "duration": int(floorf(t)), "events": [], "story": story.duplicate(true), "segments": segments,
			"unlocks": {"double": true, "duck": true, "powers": not (course.powers as Array).is_empty(), "bone": true}, "level": level,
			"final_at": float((segments[-1] as Array)[0]) if not segments.is_empty() else 0.8,
			"speed": [float(base[0]) * float(lv.speed) * pace, float(base[1]) * float(lv.speed) * pace], "hit_window": 0.2, "course": course}
	if not buddy.is_empty():
		result["buddy"] = buddy.duplicate(true)
		if str(buddy.get("effect", "")) == "longer_warn":
			result["warn_seconds"] = 1.0 + float(buddy.get("value", 0))
	var w := world(result)
	var events: Array = []
	for dig: Dictionary in w.digs:
		events.append({"t": _time_at(w, float(dig.x)), "kind": "scent", "id": "scent"})
	var first_pigeons := true
	for hazard: Dictionary in w.hazards:
		if str(hazard.kind) != "pigeons":
			continue
		var event := {"t": float(hazard.t_col), "kind": "scare", "id": "pigeons"}
		if first_pigeons and not story.is_empty():
			event = {"t": float(hazard.t_col), "kind": "story", "id": str(story.get("id", "")), "scare": str(story.get("scare", "")),
					"friend": str(story.get("friend", "")), "forced_calm": bool(story.get("forced_calm", false))}
		first_pigeons = false
		events.append(event)
	for spot: Dictionary in w.friends:
		events.append({"t": _time_at(w, float(spot.x)), "kind": "friend", "id": str(spot.id)})
	for bone: Dictionary in w.bones:
		events.append({"t": _time_at(w, float(bone.x)), "kind": "bone", "id": "bone_gold"})
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) < float(b.t))
	for i in events.size():
		events[i]["i"] = i
		events[i]["t"] = snappedf(clampf(float(events[i].t) / t, 0.0, 1.0), 0.001)
	result.events = events
	return result


## Monta a ordem dos trechos: começo, miolo (cheiros, ossos, sustos, amigo, brincadeira e respiro) e reta final.
static func _compose(d: Dictionary, cfg: Dictionary, block: Dictionary, rng: RandomNumberGenerator, level: int, story: Dictionary, friend: String, buddy: Dictionary) -> Array[String]:
	var lv := level_cfg(level, d)
	var max_d := int(lv.max_d)
	var roles := {}
	for chunk: Dictionary in d.chunks:
		if not roles.has(str(chunk.role)):
			roles[str(chunk.role)] = []
		(roles[str(chunk.role)] as Array).append(chunk)
	var effect := str(buddy.get("effect", ""))
	var body: Array = []  # [{id, role}]
	# Cheiros: exatamente os do caminho, todos diferentes; os fáceis primeiro, os difíceis só se faltar.
	var finds: Array = _shuffled(roles.find, rng)
	var ranked: Array = []
	for hard in [0, 1, 2, 3]:
		for chunk: Dictionary in finds:
			if maxi(0, int(chunk.d) - max_d) == hard:
				ranked.append(chunk)
	var scents := int(block.get("scents", 0)) + (int(buddy.get("value", 0)) if effect == "more_scents" else 0)
	for i in mini(scents, ranked.size()):
		body.append({"id": str(ranked[i].id), "role": "find"})
	# Três ossos: um trecho de osso por osso (repete se a dificuldade não dá três).
	var bones: Array = []
	for chunk: Dictionary in _shuffled(roles.bone, rng):
		if int(chunk.d) <= max_d:
			bones.append(chunk)
	for i in int(cfg.get("bones", 3)):
		if not bones.is_empty():
			body.append({"id": str(bones[i % bones.size()].id), "role": "bone"})
	var scares := 0
	if int(block.get("scare_count", 0)) > 0:
		scares = mini(int(block.scare_count) + (1 if level >= 5 else 0), int(lv.get("scares", 1)))
	if not story.is_empty():
		scares = maxi(1, scares)
	for i in scares:
		body.append({"id": str(roles.scare[i % (roles.scare as Array).size()].id), "role": "scare"})
	if friend != "" or not buddy.is_empty():
		body.append({"id": str(roles.friend[0].id), "role": "friend"})
	# Brincadeira (e um respiro a cada ~5 trechos) até completar o tempo do caminho.
	var seconds := float(cfg.seconds)
	var speed := 1.1 * float(lv.speed)
	var sec_per_col := float(d.tile.w) * pow(speed, float(d.tile.speed_exp)) / (float(cfg.speed[0]) * speed)
	var cols := float((roles.start as Array)[0].w) + float((roles.final as Array)[0].w)
	for item: Dictionary in body:
		cols += float(chunk_def(item.id, d).w)
	var plays: Array = []
	for chunk: Dictionary in roles.play:
		if int(chunk.d) <= max_d:
			plays.append(chunk)
	var used := {}
	var added := 0
	var rested := false
	while added < 20:
		var chunk: Dictionary
		if not rested and body.size() >= 8 and added >= 1:
			chunk = (roles.rest as Array)[0]
			rested = true
		else:
			var pool: Array = []
			var top: Array = []
			for option: Dictionary in plays:
				if used.has(str(option.id)):
					continue
				pool.append(option)
				if int(option.d) == max_d:
					top.append(option)
			if pool.is_empty():
				used.clear()
				continue
			var from: Array = top if not top.is_empty() and rng.randf() < float(lv.get("hard", 0.0)) else pool
			chunk = from[rng.randi() % from.size()]
		var estimate := (cols + float(chunk.w)) * sec_per_col
		if added >= 1 and (cols * sec_per_col >= seconds - 0.5 or estimate > seconds + 3.5):
			break
		if added == 0 and estimate > seconds + 5.6:
			break
		used[str(chunk.id)] = true
		body.append({"id": str(chunk.id), "role": str(chunk.role)})
		cols += float(chunk.w)
		added += 1
	var order := _order(body, rng, effect == "early_scents")
	var result: Array[String] = [str((roles.start as Array)[0].id)]
	for item: Dictionary in order:
		result.append(str(item.id))
	result.append(str((roles.final as Array)[0].id))
	return result


## Ordena o miolo: nunca o mesmo trecho seguido, nunca dois cheiros seguidos, ossos repetidos com 3 trechos no meio.
static func _order(body: Array, rng: RandomNumberGenerator, early: bool) -> Array:
	var best: Array = body
	for gap in [3, 2, 1]:
		for attempt in 200:
			var left: Array = _shuffled(body, rng)
			var out: Array = []
			while not left.is_empty():
				var options: Array = []
				var finds_left := 0
				for item: Dictionary in left:
					if str(item.role) == "find":
						finds_left += 1
				for item: Dictionary in left:
					var ok := true
					if not out.is_empty():
						var before: Dictionary = out[-1]
						if str(before.id) == str(item.id) or (str(before.role) == "find" and str(item.role) == "find"):
							ok = false
					if ok and str(item.role) == "bone":
						for back in mini(gap, out.size()):
							if str((out[out.size() - 1 - back] as Dictionary).id) == str(item.id):
								ok = false
					if ok:
						options.append(item)
				if options.is_empty():
					break
				# Cheiros não podem sobrar para o fim: quando faltam separadores, o cheiro entra já.
				var forced: Array = []
				if finds_left > 0 and (early or finds_left * 2 - 1 >= left.size()):
					for item: Dictionary in options:
						if str(item.role) == "find":
							forced.append(item)
				var from: Array = forced if not forced.is_empty() else options
				var pick: Dictionary = from[rng.randi() % from.size()]
				left.erase(pick)
				out.append(pick)
			if left.is_empty():
				return out
			best = out + left
	return best


static func _place_powers(d: Dictionary, ids: Array, rng: RandomNumberGenerator, count: int) -> Array:
	var spots: Array = []
	for i in ids.size():
		var def := chunk_def(ids[i], d)
		if str(def.role) in ["play", "rest"]:
			spots.append(i)
	spots = _shuffled(spots, rng)
	var kinds := _shuffled(["magnet", "bandana", "turbo"], rng)
	var result: Array = []
	for n in mini(count, mini(spots.size(), kinds.size())):
		var def := chunk_def(ids[spots[n]], d)
		var col := int(def.w) / 2
		var ground := str(def.ground)
		while col > 0 and ground[col] == "~":
			col -= 1
		result.append({"id": kinds[n], "chunk": spots[n], "col": col})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.chunk) < int(b.chunk))
	return result


static func _shuffled(list: Array, rng: RandomNumberGenerator) -> Array:
	var out := list.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var swap: Variant = out[i]
		out[i] = out[j]
		out[j] = swap
	return out


# --- Mundo ------------------------------------------------------------------------------------------------------------

## Mundo do plano em unidades, listas ordenadas por x:
## chunks {id,x0,x1,t0,t1,speed,tile}, blocks {x0,x1,top}, waters {x0,x1}, plats {i,x0,x1,top,skin,bounce,launch},
## movers {i,x0,x1,a,b,top,period,t0,skin}, hazards {i,kind,x,y,box,w,y0,y1,vx,t_start,t_col,sign,event?}, treats {i,x,y},
## puffs {i,trail,n,x,y}, digs {trail,event,x,y}, bones {i,event,x,y}, friends {event,id,x,y}, powers {i,id,x,y}, end, seconds.
## `event` = índice em `plan.events` (preenchido quando o plano já os tem).
static func world(p: Dictionary) -> Dictionary:
	var d := data()
	var course: Dictionary = p.course
	var phys: Dictionary = d.physics
	var row := float(d.tile.row)
	var out := {"chunks": [], "blocks": [], "waters": [], "plats": [], "movers": [], "hazards": [], "treats": [], "puffs": [],
			"digs": [], "bones": [], "friends": [], "powers": [], "end": float(course.length), "seconds": float(course.seconds)}
	var t := 0.0
	var trail := 0
	var forgive := float(phys.get("forgive", 6.0))
	var warn := float(p.get("warn_seconds", 1.0)) - 1.0 + float(phys.get("pigeon_warn", 1.2))
	for entry: Dictionary in course.chunks:
		var def := chunk_def(str(entry.id), d)
		var x0 := float(entry.x)
		var tile := float(entry.tile)
		var speed := float(entry.speed)
		var span := float(def.w) * tile / speed
		out.chunks.append({"id": str(entry.id), "x0": x0, "x1": x0 + float(def.w) * tile, "t0": t, "t1": t + span, "speed": speed, "tile": tile})
		var ground := str(def.ground)
		for col in ground.length():
			var cx0 := x0 + float(col) * tile
			var cx1 := cx0 + tile
			if ground[col] == "~":
				if not out.waters.is_empty() and absf(float(out.waters[-1].x1) - cx0) < 0.01:
					out.waters[-1].x1 = cx1
				else:
					out.waters.append({"x0": cx0, "x1": cx1})
				continue
			var top := float(int(ground[col])) * row
			if not out.blocks.is_empty() and absf(float(out.blocks[-1].x1) - cx0) < 0.01 and is_equal_approx(float(out.blocks[-1].top), top):
				out.blocks[-1].x1 = cx1
			else:
				out.blocks.append({"x0": cx0, "x1": cx1, "top": top})
		for plat: Array in def.get("plats", []):
			out.plats.append({"x0": x0 + float(plat[1]) * tile, "x1": x0 + float(plat[2]) * tile, "top": float(plat[3]) * row,
					"skin": str(plat[0]), "bounce": str(plat[0]) == "awning", "launch": str(plat[0]) == "seesaw"})
		for mover: Array in def.get("movers", []):
			out.movers.append({"x0": x0 + float(mover[1]) * tile, "x1": x0 + float(mover[2]) * tile, "a": float(mover[3]) * row,
					"b": float(mover[4]) * row, "top": float(mover[3]) * row, "period": float(mover[5]), "t0": t, "skin": str(mover[0])})
		for key: String in def.get("rows", {}):
			var line := str(def.rows[key])
			var y := float(key.to_int()) * row
			for col in line.length():
				var x := x0 + (float(col) + 0.5) * tile
				var t_col := t + (x - x0) / speed
				match line[col]:
					"o":
						out.treats.append({"x": x, "y": y + 20.0})
					":":
						out.treats.append({"x": x - tile * 0.25, "y": y + 20.0})
						out.treats.append({"x": x + tile * 0.25, "y": y + 20.0})
					"B":
						out.bones.append({"x": x, "y": y + 20.0})
					"F":
						if str(course.get("friend", "")) != "":
							out.friends.append({"id": str(course.friend), "x": x, "y": y})
					"^":
						out.hazards.append(_hazard("pot", x, y, 26.0 - forgive, y, y + 24.0, 0.0, 0.0, t_col))
					"h":
						out.hazards.append(_hazard("hedgehog", x, y, 26.0 - forgive, y, y + 24.0, -25.0, t_col - 1.6, t_col))
					"b":
						out.hazards.append(_hazard("ball", x, y, 26.0 - forgive, y, y + 24.0, -80.0, t_col - 1.0, t_col))
					"T":
						var kinds := ["bunting", "branch", "hive"]
						var kind: String = kinds[absi(hash("%d:%d:%d" % [int(p.seed), out.chunks.size(), col])) % 3]
						var high := 70.0 if kind == "bunting" else 116.0
						out.hazards.append(_hazard(kind, x, y, 30.0 - forgive, y + 26.0, y + high, 0.0, 0.0, t_col))
					"!":
						out.hazards.append(_hazard("pigeons", x, y, 36.0 - forgive, y + 24.0, y + 120.0, -0.5 * speed, t_col - warn, t_col))
		for arc: Array in def.get("arcs", []):
			_arc(out, def, arc, x0, tile, speed, d)
		if def.has("scent"):
			var n := 0
			for point: Array in def.scent:
				out.puffs.append({"trail": trail, "n": n, "x": x0 + float(point[0]) * tile, "y": float(point[1]) * row + 20.0})
				n += 1
			out.digs.append({"trail": trail, "x": x0 + float(def.dig[0]) * tile, "y": float(def.dig[1]) * row})
			trail += 1
		for power: Dictionary in course.get("powers", []):
			if int(power.chunk) == out.chunks.size() - 1:
				var col := int(power.col)
				out.powers.append({"id": str(power.id), "x": x0 + (float(col) + 0.5) * tile, "y": float(int(ground[col])) * row + 60.0})
		t += span
	for key: String in ["plats", "movers", "hazards", "treats", "puffs", "digs", "bones", "friends", "powers"]:
		var list: Array = out[key]
		if key in ["plats", "movers"]:
			list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.x0) < float(b.x0))
		else:
			list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.x) < float(b.x))
		if key != "digs" and key != "friends":
			for i in list.size():
				list[i]["i"] = i
	# Placa de seta no primeiro obstáculo de cada tipo.
	var seen := {}
	for hazard: Dictionary in out.hazards:
		hazard["sign"] = not seen.has(str(hazard.kind))
		seen[str(hazard.kind)] = true
	_link_events(out, p.get("events", []))
	return out


static func _hazard(kind: String, x: float, y: float, w: float, y0: float, y1: float, vx: float, t_start: float, t_col: float) -> Dictionary:
	return {"kind": kind, "x": x, "y": y, "w": w, "y0": y0, "y1": y1, "box": Rect2(-w * 0.5, y0 - y, w, y1 - y0), "vx": vx, "t_start": t_start, "t_col": t_col}


## Posição do obstáculo no relógio `t` (a mesma para a tela e a colisão). Pombos só existem a partir de `t_start`.
static func hazard_x(h: Dictionary, t: float) -> float:
	var vx := float(h.vx)
	if vx == 0.0:
		return float(h.x)
	if str(h.kind) == "pigeons":
		return float(h.x) + vx * (maxf(t, float(h.t_start)) - float(h.t_col))
	return float(h.x) + vx * maxf(0.0, t - float(h.t_start))


static func mover_top(m: Dictionary, t: float) -> float:
	var phase := maxf(0.0, t - float(m.t0)) / float(m.period)
	return float(m.a) + (float(m.b) - float(m.a)) * (0.5 - 0.5 * cos(TAU * phase))


static func _link_events(w: Dictionary, events: Array) -> void:
	var queues := {"scent": [], "scare": [], "friend": [], "bone": []}
	for event: Dictionary in events:
		var kind := str(event.kind)
		if kind == "story":
			kind = "scare"
		if queues.has(kind):
			(queues[kind] as Array).append(int(event.i))
	var n := 0
	for dig: Dictionary in w.digs:
		dig["event"] = queues.scent[n] if n < (queues.scent as Array).size() else -1
		n += 1
	n = 0
	for hazard: Dictionary in w.hazards:
		if str(hazard.kind) == "pigeons":
			hazard["event"] = queues.scare[n] if n < (queues.scare as Array).size() else -1
			n += 1
	n = 0
	for spot: Dictionary in w.friends:
		spot["event"] = queues.friend[n] if n < (queues.friend as Array).size() else -1
		n += 1
	n = 0
	for bone: Dictionary in w.bones:
		bone["event"] = queues.bone[n] if n < (queues.bone as Array).size() else -1
		n += 1


## Biscoitos na trajetória REAL do salto, em torno da coluna do ponto alto (mesma integração da `Run`).
static func _arc(out: Dictionary, def: Dictionary, arc: Array, x0: float, tile: float, speed: float, d: Dictionary) -> void:
	var phys: Dictionary = d.physics
	var apex_col := float(arc[0])
	var from := float(arc[1]) * float(d.tile.row)
	var kind := str(arc[2])
	var y := from
	var vy := float(phys.jump_v)
	if kind == "bounce":
		vy = float(phys.bounce_v)
	elif kind == "launch":
		vy = float(phys.launch_v)
	var ys: Array[float] = [y]
	var apex := 0
	var second := kind == "double"
	var cut := kind == "tap"
	for step in 120:
		if cut and float(step) * STEP >= float(phys.min_hold) and vy > 0.0:
			vy *= float(phys.jump_cut)
			cut = false
		if second and vy <= 0.0:
			vy = float(phys.double_v)
			second = false
		vy -= float(phys.gravity_up if vy > 0.0 else phys.gravity_down) * STEP
		y += vy * STEP
		ys.append(y)
		if y > ys[apex]:
			apex = ys.size() - 1
		if y < from - 40.0:
			break
	var apex_x := x0 + apex_col * tile
	# Saltos de toldo/gangorra: o salto real parte do meio da plataforma.
	if kind in ["bounce", "launch"]:
		var skin := "awning" if kind == "bounce" else "seesaw"
		for plat: Array in def.get("plats", []):
			if str(plat[0]) == skin:
				apex_x = x0 + (float(plat[1]) + float(plat[2])) * 0.5 * tile + float(apex) * STEP * speed
				break
	var offsets: Array[float] = []
	var count := 5
	var gap := float(apex) * STEP * 0.34
	match kind:
		"double":
			count = 7
			gap = 0.1
		"bounce":
			count = 7
			gap = 0.11
		"launch":
			count = 7
			gap = 0.13
	for k in count:
		offsets.append((float(k) - float(count - 1) * 0.5) * gap)
	for off in offsets:
		var index := clampi(apex + roundi(off / STEP), 0, ys.size() - 1)
		out.treats.append({"x": apex_x + float(index - apex) * STEP * speed, "y": ys[index] + 20.0})


static func x_at(w: Dictionary, t: float) -> float:
	var chunk: Dictionary = w.chunks[-1]
	for c: Dictionary in w.chunks:
		if t < float(c.t1):
			chunk = c
			break
	return float(chunk.x0) + (t - float(chunk.t0)) * float(chunk.speed)


static func _time_at(w: Dictionary, x: float) -> float:
	for c: Dictionary in w.chunks:
		if x < float(c.x1):
			return float(c.t0) + (x - float(c.x0)) / float(c.speed)
	return float(w.seconds)


# --- Corrida ----------------------------------------------------------------------------------------------------------

class Run:
	extends RefCounted
	## Uma corrida no percurso, passo fixo de 1/60 s. Entradas: press/release de Pular e Agachar; `out` = o que houve no
	## último passo. `clone()` copia só o estado (o mundo é compartilhado).

	const GONE_PUFF := 100000
	const GONE_HAZARD := 200000
	const GONE_BONE := 300000
	const GONE_POWER := 400000
	const GONE_FRIEND := 500000

	var plan: Dictionary
	var world: Dictionary
	var rules: Dictionary

	var t := 0.0
	var x := 0.0
	var y := 0.0
	var vy := 0.0
	var grounded := true
	var ducking := false
	var state := "run"
	var air_jumps := 1
	var hurt_left := 0.0
	var on := -1  ## id da plataforma (índice em plats; 10000+ = balsa; -1 = chão ou no ar)
	var done := false
	var out: Array = []

	var score := 0
	var chain := 0
	var mult := 1
	var max_chain := 0
	var max_mult := 1
	var treats := 0
	var bones := 0
	var trails := 0
	var hurts := 0
	var splashes := 0
	var dug: Array = []
	var held: Array = []
	var greeted: Array = []
	var powers_got: Array = []
	var bone_events: Array = []

	var jump_held := false
	var duck_held := false
	var _want_jump := false
	var _want_duck := false
	var _cut := false
	var _can_cut := false
	var _jump_age := 0.0
	var _buffer := 0.0
	var _coyote := 0.0
	var _duck_min := 0.0
	var _rescue := 0.0
	var magnet_left := 0.0
	var turbo_left := 0.0
	var friend_left := 0.0
	var shield := false
	var forgive_left := 0
	var forgive_scare_left := 0
	var puffs_got: Array = []  ## patinhas pegas por trilha
	var gone := {}
	var _duck_seen := {}
	var _scare_bad := {}

	var _chunk := 0
	var _lo_block := 0
	var _lo_plat := 0
	var _lo_mover := 0
	var _lo_treat := 0
	var _lo_puff := 0
	var _lo_hazard := 0
	var _lo_bone := 0
	var _lo_dig := 0
	var _lo_friend := 0
	var _lo_power := 0

	func _init(p: Dictionary = {}, w: Dictionary = {}, r: Dictionary = {}) -> void:
		if p.is_empty():
			return
		plan = p
		world = w
		rules = r
		var aids: Dictionary = p.get("aids", {}) if p.get("aids", {}) is Dictionary else {}
		forgive_left = int(aids.get("forgive", 0))
		forgive_scare_left = int(aids.get("forgive_scare", 0))
		for dig: Dictionary in w.digs:
			puffs_got.append(0)
		if not w.blocks.is_empty():
			y = float(w.blocks[0].top)

	func press_jump() -> void:
		jump_held = true
		_want_jump = true

	func release_jump() -> void:
		jump_held = false
		_cut = true

	func press_duck() -> void:
		duck_held = true
		_want_duck = true

	func release_duck() -> void:
		duck_held = false

	func clone() -> Run:
		var c := Run.new()
		c.plan = plan
		c.world = world
		c.rules = rules
		c.t = t
		c.x = x
		c.y = y
		c.vy = vy
		c.grounded = grounded
		c.ducking = ducking
		c.state = state
		c.air_jumps = air_jumps
		c.hurt_left = hurt_left
		c.on = on
		c.done = done
		c.score = score
		c.chain = chain
		c.mult = mult
		c.max_chain = max_chain
		c.max_mult = max_mult
		c.treats = treats
		c.bones = bones
		c.trails = trails
		c.hurts = hurts
		c.splashes = splashes
		c.dug = dug.duplicate()
		c.held = held.duplicate()
		c.greeted = greeted.duplicate()
		c.powers_got = powers_got.duplicate()
		c.bone_events = bone_events.duplicate()
		c.jump_held = jump_held
		c.duck_held = duck_held
		c._want_jump = _want_jump
		c._want_duck = _want_duck
		c._cut = _cut
		c._can_cut = _can_cut
		c._jump_age = _jump_age
		c._buffer = _buffer
		c._coyote = _coyote
		c._duck_min = _duck_min
		c._rescue = _rescue
		c.magnet_left = magnet_left
		c.turbo_left = turbo_left
		c.friend_left = friend_left
		c.shield = shield
		c.forgive_left = forgive_left
		c.forgive_scare_left = forgive_scare_left
		c.puffs_got = puffs_got.duplicate()
		c.gone = gone.duplicate()
		c._duck_seen = _duck_seen.duplicate()
		c._scare_bad = _scare_bad.duplicate()
		c._chunk = _chunk
		c._lo_block = _lo_block
		c._lo_plat = _lo_plat
		c._lo_mover = _lo_mover
		c._lo_treat = _lo_treat
		c._lo_puff = _lo_puff
		c._lo_hazard = _lo_hazard
		c._lo_bone = _lo_bone
		c._lo_dig = _lo_dig
		c._lo_friend = _lo_friend
		c._lo_power = _lo_power
		return c

	func step() -> void:
		if not out.is_empty():
			out = []
		if done:
			return
		var dt := LeashCourse.STEP
		var phys: Dictionary = rules.physics
		t += dt
		var chunks: Array = world.chunks
		while _chunk < chunks.size() - 1 and t >= float((chunks[_chunk] as Dictionary).t1):
			_chunk += 1
		var chunk: Dictionary = chunks[_chunk]
		x = float(chunk.x0) + (t - float(chunk.t0)) * float(chunk.speed)
		if hurt_left > 0.0:
			hurt_left -= dt
		if magnet_left > 0.0:
			magnet_left -= dt
		if turbo_left > 0.0:
			turbo_left -= dt
		if friend_left > 0.0:
			friend_left -= dt
		if state == "rescue":
			_step_rescue(dt, phys)
		else:
			_step_body(dt, phys)
		_advance()
		if state != "rescue":
			_collect(phys)
			_hazards(phys)
		if x >= float(world.end):
			done = true
			out.append({"kind": "end"})

	# --- corpo ---

	func _step_body(dt: float, phys: Dictionary) -> void:
		var was := y
		if _buffer > 0.0:
			_buffer -= dt
		if _coyote > 0.0:
			_coyote -= dt
		if _duck_min > 0.0:
			_duck_min -= dt
		if _want_jump:
			_want_jump = false
			_jump_press(phys)
		if _want_duck:
			_want_duck = false
			_duck_min = float(phys.duck_min)
			if not grounded:
				vy = float(phys.fall_fast_v)
		if grounded:
			_step_ground(phys)
		else:
			_jump_age += dt
			if _cut and _can_cut and _jump_age >= float(phys.min_hold) - 0.0001:
				if vy > 0.0:
					vy *= float(phys.jump_cut)
				_can_cut = false
			vy -= float(phys.gravity_up if vy > 0.0 else phys.gravity_down) * dt
			vy = maxf(vy, float(phys.fall_max_v))
			y += vy * dt
			_step_land(was, dt, phys)
		if y < float(phys.water_y):
			_splash(phys)
		ducking = grounded and (duck_held or _duck_min > 0.0)
		state = "run" if grounded else ("rescue" if state == "rescue" else "air")

	func _jump_press(phys: Dictionary) -> void:
		if grounded or _coyote > 0.0:
			_jump(float(phys.jump_v), "jump", true)
			return
		if vy < 0.0:
			var top := _surface_below()
			if top > -9000.0:
				var h := maxf(y - top, 0.0)
				var g := float(phys.gravity_down)
				if (vy + sqrt(vy * vy + 2.0 * g * h)) / g <= float(phys.buffer):
					_buffer = float(phys.buffer)
					return
		if air_jumps > 0:
			air_jumps -= 1
			vy = float(phys.double_v)
			_can_cut = false
			out.append({"kind": "double"})
		else:
			_buffer = float(phys.buffer)

	func _jump(speed: float, kind: String, cuttable: bool) -> void:
		vy = speed
		grounded = false
		on = -1
		air_jumps = 1
		_coyote = 0.0
		_buffer = 0.0
		_duck_min = 0.0
		_jump_age = 0.0
		_can_cut = cuttable
		if cuttable:
			_cut = not jump_held
		out.append({"kind": kind, "x": x, "y": y})

	func _step_ground(phys: Dictionary) -> void:
		# Segue a balsa; senão procura o apoio na mesma altura (ou um degrau pequeno acima).
		var support := -9999.0
		var found := -1
		if on >= 10000:
			var m: Dictionary = world.movers[on - 10000]
			if x >= float(m.x0) - LeashCourse.FEET and x <= float(m.x1) + LeashCourse.FEET:
				y = LeashCourse.mover_top(m, t)
				support = y
				found = on
		if found < 0:
			var plats: Array = world.plats
			var i := _lo_plat
			while i < plats.size() and float(plats[i].x0) - LeashCourse.FEET <= x:
				var plat: Dictionary = plats[i]
				if x <= float(plat.x1) + LeashCourse.FEET and absf(float(plat.top) - y) <= 4.0 and float(plat.top) > support:
					support = float(plat.top)
					found = i
				i += 1
			var movers: Array = world.movers
			i = _lo_mover
			while i < movers.size() and float(movers[i].x0) - LeashCourse.FEET <= x:
				var m: Dictionary = movers[i]
				var top := LeashCourse.mover_top(m, t)
				if x <= float(m.x1) + LeashCourse.FEET and absf(top - y) <= 4.0 and top > support:
					support = top
					found = 10000 + i
				i += 1
		var blocks: Array = world.blocks
		var b := _lo_block
		var wall := -9999.0
		while b < blocks.size() and float(blocks[b].x0) - LeashCourse.FEET <= x:
			var block: Dictionary = blocks[b]
			b += 1
			if x > float(block.x1) + LeashCourse.FEET:
				continue
			var top := float(block.top)
			if absf(top - y) <= 4.0:
				if top > support:
					support = top
					found = -1
			elif top > y and x >= float(block.x0) and x <= float(block.x1):
				wall = maxf(wall, top)
		if wall > -9000.0:
			if wall - y <= LeashCourse.CLIMB:
				support = wall
				found = -1
			else:
				_wall(wall)
				return
		if support <= -9000.0:
			grounded = false
			on = -1
			vy = 0.0
			_coyote = float(phys.coyote)
			air_jumps = 1
			_jump_age = 1.0
			_can_cut = false
			return
		y = support
		on = found
		# Correndo para cima da gangorra: o amigo pula do outro lado.
		var seesaws: Array = world.plats
		var s := _lo_plat
		while s < seesaws.size() and float(seesaws[s].x0) <= x:
			var plank: Dictionary = seesaws[s]
			var middle := (float(plank.x0) + float(plank.x1)) * 0.5
			if bool(plank.launch) and x >= middle and x - float((world.chunks[_chunk] as Dictionary).speed) * LeashCourse.STEP < middle and absf(float(plank.top) - y) < 1.0:
				_award(int(rules.points.launch), false)
				_jump(float(phys.launch_v), "launch", false)
				return
			s += 1

	func _step_land(was: float, dt: float, phys: Dictionary) -> void:
		var best := -9999.0
		var found := -1
		var wall := -9999.0
		var blocks: Array = world.blocks
		var i := _lo_block
		while i < blocks.size() and float(blocks[i].x0) - LeashCourse.FEET <= x:
			var block: Dictionary = blocks[i]
			i += 1
			if x > float(block.x1) + LeashCourse.FEET:
				continue
			var top := float(block.top)
			if vy <= 0.0 and y <= top and was >= top - 6.0:
				if top > best:
					best = top
					found = -1
			elif y < top and x >= float(block.x0) and x <= float(block.x1):
				if top - y > LeashCourse.CLIMB:
					wall = maxf(wall, top)
				elif vy <= 0.0 and top > best:
					best = top
					found = -1
		if vy <= 0.0:
			var plats: Array = world.plats
			i = _lo_plat
			while i < plats.size() and float(plats[i].x0) - LeashCourse.FEET <= x:
				var plat: Dictionary = plats[i]
				var top := float(plat.top)
				if x <= float(plat.x1) + LeashCourse.FEET and y <= top and was >= top - 6.0 and top >= best:
					best = top
					found = i
				i += 1
			var movers: Array = world.movers
			i = _lo_mover
			while i < movers.size() and float(movers[i].x0) - LeashCourse.FEET <= x:
				var m: Dictionary = movers[i]
				if x <= float(m.x1) + LeashCourse.FEET:
					var top := LeashCourse.mover_top(m, t)
					if y <= top and was >= LeashCourse.mover_top(m, t - dt) - 6.0 and top > best:
						best = top
						found = 10000 + i
				i += 1
		if wall > best:
			_wall(wall)
			return
		if best <= -9000.0:
			return
		y = best
		vy = 0.0
		grounded = true
		on = found
		air_jumps = 1
		_cut = false
		_can_cut = false
		if found >= 0 and found < 10000:
			var plat: Dictionary = world.plats[found]
			if bool(plat.bounce):
				_jump(float(phys.bounce_v), "bounce", false)
				return
			if bool(plat.launch):
				_award(int(rules.points.launch), false)
				_jump(float(phys.launch_v), "launch", false)
				return
		out.append({"kind": "land", "x": x, "y": y, "on": found})
		if _buffer > 0.0:
			_jump(float(phys.jump_v), "jump", true)

	## Degrau alto na frente: tropeça e um pulinho o põe em cima (nunca trava).
	func _wall(top: float) -> void:
		_hurt("wall")
		y = top + 1.0
		vy = 160.0
		grounded = false
		on = -1
		air_jumps = 1
		_can_cut = false

	func _splash(phys: Dictionary) -> void:
		state = "rescue"
		_rescue = 0.0
		splashes += 1
		_break_chain()
		grounded = false
		on = -1
		vy = 0.0
		_buffer = 0.0
		ducking = false
		out.append({"kind": "splash", "x": x, "y": float(phys.water_y)})

	func _step_rescue(dt: float, phys: Dictionary) -> void:
		_want_jump = false
		_want_duck = false
		_rescue += dt
		y = move_toward(y, float(phys.rescue_h), 450.0 * dt)
		if _rescue < float(phys.rescue_min):
			return
		var blocks: Array = world.blocks
		var i := _lo_block
		while i < blocks.size() and float(blocks[i].x0) <= x - 40.0:
			if float(blocks[i].x1) >= x + 40.0:
				state = "air"
				vy = 0.0
				air_jumps = 1
				_jump_age = 1.0
				_can_cut = false
				hurt_left = 0.5
				out.append({"kind": "rescued", "x": x, "y": y})
				return
			i += 1

	func _surface_below() -> float:
		var best := -9999.0
		var blocks: Array = world.blocks
		var i := _lo_block
		while i < blocks.size() and float(blocks[i].x0) - LeashCourse.FEET <= x:
			if x <= float(blocks[i].x1) + LeashCourse.FEET and float(blocks[i].top) <= y + 1.0:
				best = maxf(best, float(blocks[i].top))
			i += 1
		var plats: Array = world.plats
		i = _lo_plat
		while i < plats.size() and float(plats[i].x0) - LeashCourse.FEET <= x:
			if x <= float(plats[i].x1) + LeashCourse.FEET and float(plats[i].top) <= y + 1.0:
				best = maxf(best, float(plats[i].top))
			i += 1
		return best

	# --- listas ---

	func _advance() -> void:
		var blocks: Array = world.blocks
		while _lo_block < blocks.size() and float(blocks[_lo_block].x1) < x - 60.0:
			_lo_block += 1
		var plats: Array = world.plats
		while _lo_plat < plats.size() and float(plats[_lo_plat].x1) < x - 60.0:
			_lo_plat += 1
		var movers: Array = world.movers
		while _lo_mover < movers.size() and float(movers[_lo_mover].x1) < x - 60.0:
			_lo_mover += 1
		var list: Array = world.treats
		while _lo_treat < list.size() and float(list[_lo_treat].x) < x - 130.0:
			gone.erase(_lo_treat)
			_lo_treat += 1
		list = world.puffs
		while _lo_puff < list.size() and float(list[_lo_puff].x) < x - 60.0:
			gone.erase(GONE_PUFF + _lo_puff)
			_lo_puff += 1
		list = world.bones
		while _lo_bone < list.size() and float(list[_lo_bone].x) < x - 60.0:
			gone.erase(GONE_BONE + _lo_bone)
			_lo_bone += 1

	func _collect(phys: Dictionary) -> void:
		var cx := x
		var cy := y + 20.0
		var pick := float(phys.pick_r)
		var near := pick
		if plan.has("buddy"):
			near = maxf(near, 40.0)
		if friend_left > 0.0:
			near = maxf(near, 60.0)
		if magnet_left > 0.0:
			near = maxf(near, float(phys.magnet_r))
		var points: Dictionary = rules.points
		var list: Array = world.treats
		var i := _lo_treat
		var limit := cx + near
		var near2 := near * near
		while i < list.size() and float(list[i].x) <= limit:
			var item: Dictionary = list[i]
			var dx := float(item.x) - cx
			var dy := float(item.y) - cy
			if dx * dx + dy * dy <= near2 and not gone.has(i):
				gone[i] = true
				treats += 1
				_award(int(points.treat), true)
				out.append({"kind": "treat", "i": i, "x": item.x, "y": item.y})
			i += 1
		var pick2 := pick * pick
		list = world.puffs
		i = _lo_puff
		limit = cx + pick
		while i < list.size() and float(list[i].x) <= limit:
			var item: Dictionary = list[i]
			var dx := float(item.x) - cx
			var dy := float(item.y) - cy
			if dx * dx + dy * dy <= pick2 and not gone.has(GONE_PUFF + i):
				gone[GONE_PUFF + i] = true
				puffs_got[int(item.trail)] += 1
				_award(int(points.puff), true)
				out.append({"kind": "puff", "i": i, "trail": item.trail, "n": item.n, "x": item.x, "y": item.y})
			i += 1
		list = world.bones
		i = _lo_bone
		while i < list.size() and float(list[i].x) <= limit:
			var item: Dictionary = list[i]
			var dx := float(item.x) - cx
			var dy := float(item.y) - cy
			if dx * dx + dy * dy <= pick2 and not gone.has(GONE_BONE + i):
				gone[GONE_BONE + i] = true
				bones += 1
				bone_events.append(int(item.event))
				_award(int(points.bone), true)
				out.append({"kind": "bone", "i": i, "event": item.event, "x": item.x, "y": item.y})
			i += 1
		list = world.digs
		while _lo_dig < list.size() and float(list[_lo_dig].x) <= cx:
			var dig: Dictionary = list[_lo_dig]
			if puffs_got[int(dig.trail)] >= int(rules.scent_need):
				trails += 1
				dug.append(int(dig.event))
				_award(int(points.trail), false)
				out.append({"kind": "trail", "trail": dig.trail, "event": dig.event, "x": dig.x, "y": dig.y})
			_lo_dig += 1
		list = world.friends
		while _lo_friend < list.size() and float(list[_lo_friend].x) - 20.0 <= cx:
			var spot: Dictionary = list[_lo_friend]
			greeted.append(str(spot.id))
			friend_left = float(rules.friend_seconds)
			_award(int(points.friend), false)
			out.append({"kind": "friend", "id": spot.id, "event": spot.event, "x": spot.x, "y": spot.y})
			_lo_friend += 1
		list = world.powers
		i = _lo_power
		while i < list.size() and float(list[i].x) <= cx + 34.0:
			var item: Dictionary = list[i]
			if absf(float(item.x) - cx) <= 34.0 and absf(float(item.y) - cy) <= 34.0 and not gone.has(GONE_POWER + i):
				gone[GONE_POWER + i] = true
				powers_got.append(i)
				match str(item.id):
					"magnet":
						magnet_left = float(rules.powers.magnet_seconds)
					"turbo":
						turbo_left = float(rules.powers.turbo_seconds)
					_:
						shield = true
				out.append({"kind": "power", "i": i, "id": item.id, "x": item.x, "y": item.y})
			i += 1

	func _hazards(phys: Dictionary) -> void:
		var list: Array = world.hazards
		var body: Dictionary = phys.body
		var half := float(body.half_w)
		var top := y + float(body.duck_h if ducking else body.h)
		while _lo_hazard < list.size() and float(list[_lo_hazard].x) < x - 200.0:
			_lo_hazard += 1
		var i := _lo_hazard
		var limit := x + 260.0
		while i < list.size() and float(list[i].x) <= limit:
			var h: Dictionary = list[i]
			var key := GONE_HAZARD + i
			i += 1
			if gone.has(key):
				continue
			var pigeons := str(h.kind) == "pigeons"
			if pigeons:
				if t < float(h.t_start):
					continue
				if not _duck_seen.has(-key):
					_duck_seen[-key] = true
					out.append({"kind": "warn", "i": h.i, "event": h.get("event", -1)})
			var hx := LeashCourse.hazard_x(h, t)
			var reach := half + float(h.w) * 0.5
			var dx := hx - x
			if dx > reach:
				continue
			if dx < -reach:
				gone[key] = true
				if pigeons:
					_resolve_scare(h, key)
				else:
					_award(int(rules.points.hazard), true)
					out.append({"kind": "clear", "i": h.i})
				continue
			var hit := y < float(h.y1) and top > float(h.y0)
			if pigeons:
				if ducking:
					_duck_seen[key] = true
				if hit and turbo_left <= 0.0:
					_scare_bad[key] = true
			elif hit and turbo_left <= 0.0 and hurt_left <= 0.0:
				gone[key] = true
				_hurt(str(h.kind))

	func _resolve_scare(h: Dictionary, key: int) -> void:
		var event := int(h.get("event", -1))
		if turbo_left > 0.0 or (_duck_seen.has(key) and not _scare_bad.has(key)):
			held.append(event)
			_award(int(rules.points.scare), false)
			out.append({"kind": "scare_ok", "i": h.i, "event": event})
		else:
			if forgive_scare_left > 0:
				forgive_scare_left -= 1
			else:
				chain = 0
				mult = 1
			out.append({"kind": "scare_miss", "i": h.i, "event": event})

	func _hurt(what: String) -> void:
		if shield:
			shield = false
			hurt_left = float(rules.physics.hurt_seconds)
			out.append({"kind": "shield", "what": what, "x": x, "y": y})
			return
		hurts += 1
		hurt_left = float(rules.physics.hurt_seconds)
		_break_chain()
		out.append({"kind": "hurt", "what": what, "x": x, "y": y})

	func _break_chain() -> void:
		if forgive_left > 0:
			forgive_left -= 1
			return
		chain = 0
		mult = 1

	func _award(base: int, chains: bool) -> void:
		var points: Dictionary = rules.points
		mult = mini(int(points.mult_max), 1 + chain / int(points.mult_every))
		var scale := 1.0
		if turbo_left > 0.0:
			scale = float(rules.powers.turbo_mult)
		if base == int(points.treat) and chains and plan.has("aids"):
			scale *= float((plan.aids as Dictionary).get("treat_mult", 1.0))
		score += roundi(float(base) * mult * scale)
		max_mult = maxi(max_mult, mult)
		if chains:
			chain += 1
			max_chain = maxi(max_chain, chain)


## Uma corrida nova deste plano.
static func new_run(p: Dictionary, w: Dictionary = {}) -> Run:
	return Run.new(p, w if not w.is_empty() else world(p), data())


## Relatório de uma corrida (as chaves de hoje + `course`). `limit`/`early` como em `report_for`.
static func report_of(p: Dictionary, run: Run, elapsed: float = -1.0, early: float = -1.0) -> Dictionary:
	var results := {}
	for index: int in run.bone_events:
		results[str(index)] = "perfect"
	var report := {"elapsed": elapsed if elapsed >= 0.0 else float(p.course.seconds) + 2.0, "results": results, "dug": run.dug.duplicate(),
			"held": run.held.duplicate(), "powers": run.powers_got.duplicate(), "greeted": run.greeted.duplicate(), "level": int(p.level),
			"score": run.score, "max_combo": run.max_chain,
			"course": {"treats": run.treats, "bones": run.bones, "trails": run.trails, "hurts": run.hurts, "score": run.score, "max_mult": run.max_mult}}
	if early >= 0.0:
		report["early"] = true
		report["progress"] = early
	return report


# --- Pontos de referência ---------------------------------------------------------------------------------------------

## Pontos de referência do percurso (o `max_score`): em cada trecho, o melhor entre o caminho de cima (fileira >= 4) e o
## de baixo, mais o que é comum (trilha, obstáculos, susto, amigo, salto), com o multiplicador aplicado em ordem.
static func par(p: Dictionary) -> int:
	var d := data()
	var w := world(p)
	var points: Dictionary = d.points
	var row := float(d.tile.row)
	var items: Array = []  # [x, pontos, soma na cadeia]
	for chunk: Dictionary in w.chunks:
		var x0 := float(chunk.x0)
		var x1 := float(chunk.x1)
		var high: Array = []
		var low: Array = []
		var high_sum := 0
		var low_sum := 0
		for treat: Dictionary in w.treats:
			if float(treat.x) >= x0 and float(treat.x) < x1:
				if float(treat.y) - 20.0 >= 4.0 * row:
					high.append([treat.x, int(points.treat), true])
					high_sum += int(points.treat)
				else:
					low.append([treat.x, int(points.treat), true])
					low_sum += int(points.treat)
		for bone: Dictionary in w.bones:
			if float(bone.x) >= x0 and float(bone.x) < x1:
				if float(bone.y) - 20.0 >= 4.0 * row:
					high.append([bone.x, int(points.bone), true])
					high_sum += int(points.bone)
				else:
					low.append([bone.x, int(points.bone), true])
					low_sum += int(points.bone)
		items.append_array(high if high_sum > low_sum else low)
	for puff: Dictionary in w.puffs:
		items.append([puff.x, int(points.puff), true])
	for dig: Dictionary in w.digs:
		items.append([dig.x, int(points.trail), false])
	for h: Dictionary in w.hazards:
		items.append([h.x, int(points.scare) if str(h.kind) == "pigeons" else int(points.hazard), str(h.kind) != "pigeons"])
	for spot: Dictionary in w.friends:
		items.append([spot.x, int(points.friend), false])
	for plat: Dictionary in w.plats:
		if bool(plat.launch):
			items.append([plat.x0, int(points.launch), false])
	items.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var chain := 0
	var total := 0
	for item: Array in items:
		total += int(item[1]) * mini(int(points.mult_max), 1 + chain / int(points.mult_every))
		if bool(item[2]):
			chain += 1
	return total


## Teto absoluto de pontos (tudo, com o maior multiplicador e o turbo): nada acima disso é aceito.
static func ceiling_score(p: Dictionary) -> int:
	var d := data()
	var w := world(p)
	var points: Dictionary = d.points
	var total: int = (w.treats as Array).size() * int(points.treat) * 2 + (w.puffs as Array).size() * int(points.puff) \
			+ (w.digs as Array).size() * int(points.trail) + (w.bones as Array).size() * int(points.bone) \
			+ (w.hazards as Array).size() * int(points.scare) + (w.friends as Array).size() * int(points.friend) + (w.plats as Array).size() * int(points.launch) * 2
	return total * int(points.mult_max) * int(d.powers.turbo_mult)


# --- Relatório (contrato com o `GameState`; `LeashRules` delega para cá) -----------------------------------------------

## "" = o relatório cabe no percurso. Não refaz a corrida: confere índices, tipos e tetos.
static func validate(p: Dictionary, report: Dictionary, rules: Dictionary, _tutorial: bool = false) -> String:
	var events: Array = p.get("events", [])
	var early := LeashRules.is_early(report)
	for key: String in ["elapsed", "results", "dug", "held", "powers", "greeted", "score", "max_combo", "level", "course"]:
		if not report.has(key):
			return "Relatório incompleto: " + key
	if not LeashRules._is_number(report.level) or int(report.level) != int(p.get("level", 1)):
		return "Nível do passeio não confere"
	var limit := 2.0
	if early:
		if not report.has("progress") or not LeashRules._is_number(report.progress):
			return "Trecho andado inválido"
		var walked := float(report.progress)
		if walked < float(rules.get("early", {}).get("min", 0.2)) or walked > 1.0:
			return "Trecho andado fora do permitido"
		limit = walked + LeashRules.EARLY_MARGIN
	if not LeashRules._is_number(report.elapsed):
		return "Tempo inválido"
	if early:
		if float(report.elapsed) < float(p.duration) * LeashRules.early_progress(report) * float(rules.get("early", {}).get("slack", 0.9)) - 1.0:
			return "Tempo menor que o trecho andado"
	elif float(report.elapsed) < minf(float(rules.get("min_seconds", 25)), float(p.duration) - 1.0):
		return "Passeio curto demais"
	if not report.results is Dictionary or not report.course is Dictionary:
		return "Resultados inválidos"
	var w := world(p)
	var results: Dictionary = report.results
	for key: Variant in results.keys():
		var text := str(key)
		if not text.is_valid_int() or not LeashRules._is_kind(events, int(text), ["bone"]) or str(results[key]) != "perfect":
			return "Resultado inválido: " + text
		if early and float(events[int(text)].t) > limit:
			return "Evento fora do trecho andado: " + text
	for key: String in ["dug", "held", "powers"]:
		if not LeashRules._valid_indexes(report[key]):
			return "Lista de eventos inválida"
	for index: int in LeashRules._ints(report.dug):
		if not LeashRules._is_kind(events, index, ["scent"]) or (early and float(events[index].t) > limit):
			return "Achado inexistente: %d" % index
	for index: int in LeashRules._ints(report.held):
		if not LeashRules._is_kind(events, index, ["scare", "story"]) or (early and float(events[index].t) > limit):
			return "Susto inexistente: %d" % index
	for index: int in LeashRules._ints(report.powers):
		if index < 0 or index >= (w.powers as Array).size():
			return "Poder inexistente: %d" % index
	var friends := LeashRules.plan_friends(p, limit)
	if not report.greeted is Array:
		return "Amigos inválidos"
	for id: Variant in report.greeted as Array:
		if not id is String or str(id) not in friends:
			return "Amigo fora do passeio: " + str(id)
	if report.has("inputs") and (not report.inputs is Array or (report.inputs as Array).size() > 1000):
		return "Toques inválidos"
	var course: Dictionary = report.course
	for key: String in ["treats", "bones", "trails", "hurts", "score", "max_mult"]:
		if not LeashRules._is_number(course.get(key, null)) or float(course[key]) < 0.0:
			return "Contagem inválida: " + key
	if int(course.treats) > (w.treats as Array).size() or int(course.bones) != results.size() or int(course.trails) != (report.dug as Array).size():
		return "Contagem acima do que existe no passeio"
	if int(course.max_mult) > int(data().points.mult_max):
		return "Multiplicador impossível"
	if not LeashRules._is_number(report.score) or not LeashRules._is_number(report.max_combo) or int(report.score) != int(course.score):
		return "Pontuação inválida"
	if int(report.score) < 0 or int(report.score) > ceiling_score(p):
		return "Pontuação não confere com o passeio"
	if int(report.max_combo) < 0 or int(report.max_combo) > (w.treats as Array).size() + (w.puffs as Array).size() + (w.bones as Array).size() + (w.hazards as Array).size():
		return "Combo impossível"
	return ""


## Mesmo formato de `LeashRules.tally`: a pontuação é a da corrida (já conferida); o teto é o `par`.
static func tally(p: Dictionary, report: Dictionary, _rules: Dictionary, _limit: float = 2.0) -> Dictionary:
	var score := int(report.get("score", 0))
	var chain := int(report.get("max_combo", 0))
	var points: Dictionary = data().points
	return {"score": score, "max_score": par(p), "max_combo": chain, "excited_until": -1.0, "streak": chain,
			"mult": mini(int(points.mult_max), 1 + chain / int(points.mult_every))}


static func score_fraction(p: Dictionary, report: Dictionary, rules: Dictionary) -> float:
	var total := tally(p, report, rules)
	return clampf(float(total.score) / maxf(1.0, float(total.max_score)), 0.0, 1.0)


static func paws(p: Dictionary, report: Dictionary, rules: Dictionary) -> int:
	var fraction := score_fraction(p, report, rules)
	var result := 1
	for threshold: Variant in data().get("paws", [0.22, 0.42]):
		if fraction >= float(threshold) - 0.0001:
			result += 1
	result = mini(3, result)
	if LeashRules.is_early(report):
		result = mini(result, 1 + int(floorf(LeashRules.early_progress(report) * 3.0)))
	return result


static func plan_friends(p: Dictionary, limit: float = 2.0) -> Array[String]:
	return LeashRules.plan_friends(p, limit)


## Relatório montado do plano, sem correr: "perfect" (tudo), "story" (só a história), "none", "no_story".
static func report_for(p: Dictionary, _rules: Dictionary, mode: String = "perfect", elapsed: float = -1.0, early: float = -1.0) -> Dictionary:
	var limit := early + LeashRules.EARLY_MARGIN if early >= 0.0 else 2.0
	var w := world(p)
	var all := mode in ["perfect", "no_story"]
	var run := Run.new()
	for event: Dictionary in p.events:
		if float(event.t) > limit:
			continue
		match str(event.kind):
			"bone":
				if all:
					run.bone_events.append(int(event.i))
			"scent":
				if all:
					run.dug.append(int(event.i))
			"scare":
				if all:
					run.held.append(int(event.i))
			"story":
				if mode in ["perfect", "story"]:
					run.held.append(int(event.i))
	if all:
		for id: String in LeashRules.plan_friends(p, limit):
			run.greeted.append(id)
		for power: Dictionary in w.powers:
			run.powers_got.append(int(power.i))
		var part := clampf(early, 0.0, 1.0) if early >= 0.0 else 1.0
		run.score = roundi(float(par(p)) * part)
		run.treats = int(float((w.treats as Array).size()) * part)
		run.max_chain = run.treats
		run.max_mult = int(data().points.mult_max)
	run.bones = run.bone_events.size()
	run.trails = run.dug.size()
	var total_time := elapsed if elapsed >= 0.0 else float(p.course.seconds) + 2.0
	return report_of(p, run, total_time, early)
