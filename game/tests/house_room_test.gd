extends SceneTree
## A Casa grande ilustrada (docs/plans/isometrico/03_CASA.md, seção 6): chão, móveis que não se encostam, câmera nas
## três telas, enfeites e a porta, estação acesa, balão do fogão e o caminho liso. Fixtures em memória, sem save.

var state: Node
var db: Node
var events: Node
var main: Node
var view: Control
var failures := 0
var sheets: Array[String] = []
var worlds: Array[String] = []
const T0 := 1791936000.0
const SIZES: Array[Vector2i] = [Vector2i(360, 780), Vector2i(390, 844), Vector2i(412, 915)]
## Cada enfeite e o que o faz aparecer ("growth" = fase; "keepsakes" = lembranças dadas; "photos" = fotos no Álbum).
const RULES := {
	"paw_rug": {"photos": 6}, "star_garland": {"photos": 30}, "height_chart": {"growth": "puppy"},
	"memory_shelf": {"keepsakes": 1}, "photo_wall": {"photos": 6}, "big_portrait": {"photos": 45},
	"gold_frame": {"photos": 18}, "laundry_basket": {"growth": "teething"}, "toy_basket": {"growth": "explorer"},
}
## Tapete redondo pintado no fundo (unidades de sala).
const RUG := Rect2(349, 577, 305, 167)


func _initialize() -> void:
	_run.call_deferred()
	create_timer(240, true, false, true).timeout.connect(func() -> void:
		push_error("Casa nova: tempo esgotado")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Casa nova: " + message)


func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	events = root.get_node("Events")
	state.set_script(load("res://tests/friend_clock.gd"))
	state.test_time = T0
	state.reset()
	state.progress.seen["intro"] = true
	root.size = SIZES[0]
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	await _enter()
	_footprints()
	_floor("começo")
	state.dev_grant_upgrade("stove")
	state.dev_grant_upgrade("fridge")
	state.dev_grant_upgrade("dog_bed")
	await _settle()
	_floor("fogão, geladeira e caminha")
	state.dev_unlock_everything()
	await _settle()
	_floor("tudo")
	await _camera()
	await _ornaments()
	await _busy()
	_balloon()
	_paths()
	main.queue_free()
	await process_frame
	print("HOUSE ROOM TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _quiet() -> void:
	main.set("_chapter_done", 0)
	main.set("_announce_pending", false)
	main.set("_modal_queue", [] as Array[Callable])
	main.set("_photo_queue", [] as Array[String])
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			node.hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	state._mark_all_seen()
	events.sheet_close_requested.emit()


func _settle() -> void:
	await create_timer(0.25).timeout
	_quiet()
	view.call("_animate_objects")
	await process_frame


func _enter() -> void:
	main.call("_on_world_requested", "house", "")
	main.call("show_screen", &"map")
	await create_timer(0.7).timeout
	_quiet()
	view = main.find_child("World_house", true, false) as Control
	await _settle()


func _sprite(id: String) -> Sprite2D:
	return view.find_child(id, true, false) as Sprite2D


func _poly(points: Array) -> PackedVector2Array:
	return view.call("_polygon", points)


## 2. Nenhum móvel encosta em outro nem no que já está pintado (quem substitui o outro no mesmo lugar não conta).
func _footprints() -> void:
	var data: Dictionary = db.room("house")
	# Só os móveis (footprint) são conferidos entre si e contra o que está pintado (obstacles).
	var solids: Array[Dictionary] = []
	for entry: Dictionary in data.objects:
		if entry.has("footprint"):
			solids.append(entry)
	var furniture := solids.size()
	solids.append_array(data.obstacles)
	for i in furniture:
		for j in range(i + 1, solids.size()):
			var a := solids[i]
			var b := solids[j]
			if a.pos == b.pos if a.has("pos") and b.has("pos") else false:
				continue  # caminhas e tigelas trocam uma pela outra
			var shared := Geometry2D.intersect_polygons(_poly(a.get("footprint", a.get("polygon", []))), _poly(b.get("footprint", b.get("polygon", []))))
			check(shared.is_empty(), "%s encosta em %s" % [a.id, b.id])


## 1. Chão de uma região só, com todo destino livre e alcançável.
func _floor(tag: String) -> void:
	var walkable: Array = view.get("_walkable")
	var open := {}
	for cell: Vector2i in walkable:
		open[cell] = true
	var seen := {walkable[0]: true}
	var stack: Array[Vector2i] = [walkable[0]]
	while not stack.is_empty():
		var cell: Vector2i = stack.pop_back()
		for x in [-1, 0, 1]:
			for y in [-1, 0, 1]:
				var next := cell + Vector2i(x, y)
				if open.has(next) and not seen.has(next):
					seen[next] = true
					stack.append(next)
	check(seen.size() == walkable.size(), "%s: chão em pedaços (%d de %d)" % [tag, seen.size(), walkable.size()])
	var data: Dictionary = db.room("house")
	var spots: Dictionary = {}
	for entry: Dictionary in data.objects:
		if entry.has("approach"):
			var sprite := _sprite(str(entry.id))
			if sprite.visible and sprite.self_modulate.a > 0.0:
				spots["perto de " + str(entry.id)] = entry.approach
	for spot: Dictionary in data.spots:
		spots["spot %s" % [spot.pos]] = spot.pos
	for id: String in data.points:
		if id not in ["sleep", "bed_sleep"]:
			spots["ponto " + id] = data.points[id]
	var start: Vector2 = view.call("_point", "dog_start")
	for name: String in spots:
		var point := Vector2(spots[name][0], spots[name][1])
		var cell := Vector2i((point / 8.0).floor())
		check(open.has(cell), "%s: %s não está livre (%s)" % [tag, name, point])
		check(not (view.call("find_path", start, point) as PackedVector2Array).is_empty(), "%s: %s sem caminho" % [tag, name])


## Retângulo do desenho na tela (coordenadas da janela).
func _screen_rect(sprite: Sprite2D) -> Rect2:
	# Só o que tem tinta: os PNGs trazem margem transparente.
	var used: Rect2 = load("res://scripts/ui/ui_kit.gd").call("used_rect", sprite.texture)
	var drawn: Rect2 = sprite.get_transform() * Rect2(used.position + sprite.offset, used.size)
	var from: Vector2 = view.call("world_to_screen", drawn.position)
	return Rect2(from, (view.call("world_to_screen", drawn.end) as Vector2) - from)


func _paint_rect() -> Rect2:
	var bleed: Array = db.room("house").background_bleed
	var content: Control = view.get("_content")
	var from: Vector2 = view.call("world_to_screen", -Vector2(bleed[0], bleed[1]))
	return Rect2(from, (content.size + Vector2(bleed[0] + bleed[2], bleed[1] + bleed[3])) * float(view.get("_zoom")))


## 3. No menor zoom a pintura cobre tudo entre o topo (84 px) e as abas; na abertura o que importa cabe inteiro.
func _camera() -> void:
	for window: Vector2i in SIZES:
		root.size = window
		await create_timer(0.2).timeout
		_quiet()
		var tabs: Control = main.find_child("TabBar", true, false)
		var tabs_top := tabs.get_global_rect().position.y
		var tag := "%dx%d" % [window.x, window.y]
		view.call("_show_whole_room")
		var zone := Rect2(0.0, 84.0, view.size.x, tabs_top - 84.0)
		var parts := {}
		for id: String in ["stove", "fridge", "blender", "dog_bed", "chest", "bowl"]:
			var shown := _sprite(id)
			if not shown.visible:
				shown = _sprite({"dog_bed": "bed_luxe", "bowl": "named_bowl"}.get(id, id))
			parts[id] = _screen_rect(shown)
		parts["tapete redondo"] = Rect2(view.call("world_to_screen", RUG.position), RUG.size * float(view.get("_zoom")))
		for id: String in parts:
			check(zone.grow(1.0).encloses(parts[id]), "%s: %s cortado na abertura %s fora de %s" % [tag, id, parts[id], zone])
		var stove: Rect2 = parts.stove
		check(stove.size.x >= 65.0 and stove.size.y >= 90.0, "%s: fogão pequeno %s" % [tag, stove.size])
		view.call("_zoom_at", view.size / 2.0, 0.0)
		var least := float(view.get("_zoom"))
		var content: Control = view.get("_content")
		for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			content.position = corner * 5000.0
			view.call("_clamp_content")
			var paint := _paint_rect()
			check(paint.position.x <= 0.5 and paint.end.x >= view.size.x - 0.5, "%s: vão do lado %s" % [tag, paint])
			check(paint.position.y <= 84.5 and paint.end.y >= tabs_top - 0.5, "%s: vão em cima/embaixo %s (abas %.0f)" % [tag, paint, tabs_top])
		view.call("_show_whole_room")
		print("CASA %s: tela %s, zoom mínimo %.3f, abertura %.3f, fogão %s" % [tag, view.size, least, float(view.get("_zoom")), stove.size.round()])
	root.size = SIZES[0]
	await create_timer(0.2).timeout
	view.call("_show_whole_room")


## Zera a história e cumpre só a regra pedida.
func _fixture(rule: Dictionary) -> void:
	state.reset()
	state.progress.seen["intro"] = true
	state.growth.phase = str(rule.get("growth", "newborn"))
	if rule.has("keepsakes"):
		state.growth.delivered = {"teething": {"chew_ring": 1}}
	for i in int(rule.get("photos", 0)):
		# Direto no estado: `dev_take_photo` refaz a casca inteira a cada foto.
		state.album.photos[str(db.album.photos[i].id)] = {"at": T0, "seen": true, "rarity": 1}
	state._changed()


func _hide_walkers() -> void:
	var dog: Variant = view.get("_dog")
	if is_instance_valid(dog):
		(dog as Node2D).hide()
	for npc: Node2D in view.get("_npcs"):
		npc.hide()


## Um ponto opaco do desenho que o toque entrega a ele.
func _touch(sprite: Sprite2D) -> bool:
	var drawn: Rect2 = sprite.get_transform() * sprite.get_rect()
	for fy in [0.5, 0.35, 0.65, 0.2, 0.8, 0.9, 0.1]:
		for fx in [0.5, 0.35, 0.65, 0.2, 0.8, 0.9, 0.1]:
			var point := drawn.position + drawn.size * Vector2(fx, fy)
			if not sprite.is_pixel_opaque((point - sprite.position) / sprite.scale):
				continue
			sheets.clear()
			if view.call("_handle_tap", point) and not sheets.is_empty():
				return true
	return false


## 4. Cada enfeite com a sua regra e só com ela; o toque chama a ação; a porta leva ao Sítio.
func _ornaments() -> void:
	events.sheet_requested.connect(func(title: String, _body: Control) -> void: sheets.append(title))
	for id: String in RULES:
		var sprite := _sprite(id)
		_fixture({})
		await process_frame
		view.call("_animate_objects")
		check(not sprite.visible, "enfeite antes da regra: " + id)
		var rule: Dictionary = RULES[id]
		if rule.has("photos"):
			_fixture({"photos": int(rule.photos) - 1})
			view.call("_animate_objects")
			check(not sprite.visible, "enfeite com uma foto a menos: " + id)
		_fixture(rule)
		view.call("_animate_objects")
		check(sprite.visible, "enfeite com a regra: " + id)
	_fixture({"growth": "adult", "keepsakes": 1, "photos": 45})
	_quiet()
	await _settle()
	var titles := {"memory_shelf": "Prateleira de lembranças", "photo_wall": "Parede de fotos", "gold_frame": "Moldura dourada", "toy_basket": "Cesto de brinquedos"}
	for id: String in titles:
		_hide_walkers()
		view.call("_show_whole_room")
		check(_touch(_sprite(id)) and sheets.has(titles[id]), "toque no enfeite abre o painel: %s (%s)" % [id, sheets])
		events.sheet_close_requested.emit()
		await process_frame
	for id: String in ["height_chart", "star_garland", "big_portrait", "laundry_basket", "paw_rug"]:
		check(str(_sprite(id).get_meta("action")) == "house:" + id, "ação do enfeite: " + id)
	check(_sprite("arrival_box") == null, "a caixinha da chegada não fica na Casa")
	events.world_requested.connect(func(world: String, _target: String) -> void: worlds.append(world))
	state.progress.claimed_quests["growth_1_puppy"] = true
	state._changed()
	_hide_walkers()
	var zone: Dictionary = db.room("house").zones[0]
	var middle := Vector2.ZERO
	for point: Array in zone.polygon:
		middle += Vector2(point[0], point[1]) / zone.polygon.size()
	worlds.clear()
	view.call("_handle_tap", middle)
	check(worlds.has("farm"), "a porta leva ao Sítio (%s)" % [worlds])
	await create_timer(0.3).timeout


## 6. Fogão e liquidificador acesos enquanto produzem; fumaça só com a sala à vista.
func _busy() -> void:
	state.reset()
	state.progress.seen["intro"] = true
	state.dev_unlock_everything()
	await _enter()
	var stove := _sprite("stove")
	var blender := _sprite("blender")
	var steam: CPUParticles2D = (view.get("_steams") as Dictionary)[stove.name]
	check(stove.texture.resource_path.ends_with("/stove.png") and not steam.emitting, "fogão parado")
	var recipes := {"stove": "", "blender": ""}
	for id: String in db.recipes:
		var station := str(db.recipes[id].get("station", ""))
		if recipes.has(station) and recipes[station] == "" and not bool(db.recipes[id].get("hidden", false)):
			recipes[station] = id
	for station: String in recipes:
		state.station(station).queue.clear()
		state.station(station).enqueue(recipes[station], 100.0, state.now())
	state._changed()
	view.call("_animate_objects")
	check(stove.texture.resource_path.ends_with("stove_on.png"), "fogão aceso")
	check(blender.texture.resource_path.ends_with("blender_on.png"), "liquidificador ligado")
	check(steam.emitting, "fumaça com o fogão produzindo")
	await create_timer(0.3).timeout
	var turned := 0.0
	for i in 8:
		await process_frame
		turned = maxf(turned, absf(blender.rotation))
	check(turned > 0.001 and turned <= 0.0121, "liquidificador treme de leve (%.4f)" % turned)
	main.call("show_screen", &"pet")
	await process_frame
	check(not steam.emitting and blender.rotation == 0.0, "sala escondida: sem fumaça e sem tremer")
	main.call("show_screen", &"map")
	await create_timer(0.3).timeout
	view.call("_animate_objects")
	check(steam.emitting, "fumaça volta com a sala")
	state.test_time = T0 + 500.0
	view.call("_animate_objects")
	await process_frame
	check(stove.texture.resource_path.ends_with("/stove.png") and blender.texture.resource_path.ends_with("/blender.png"), "acabou: desenho apagado")
	check(not steam.emitting and blender.rotation == 0.0, "acabou: sem fumaça e parado")


## O móvel como está escrito em `rooms/house.json`.
func _placed(id: String) -> Dictionary:
	for data: Dictionary in db.call("room", "house").objects:
		if data.get("id", "") == id:
			return data
	return {}


## 7. Balão 16 unidades acima do desenho (ou onde a sala manda), com qualquer escala.
func _balloon() -> void:
	for id: String in ["stove", "blender"]:
		var sprite := _sprite(id)
		var station := str(sprite.get_meta("station"))
		var indicator: Node2D = sprite.get_node("ProductionIndicator")
		check(state.station(station).queue.size() > 0 and indicator.visible, id + ": balão à vista")
		var anchor: Vector2 = indicator.get("anchor")
		var on_room: Vector2 = view.call("screen_to_world", view.call("world_to_screen", sprite.position) + anchor * float(view.get("_zoom")))
		var top: float = (sprite.get_transform() * sprite.get_rect()).position.y
		var fixed: Array = _placed(id).get("balloon_at", [])
		if fixed.is_empty():
			check(absf(on_room.y - (top - 16.0)) < 1.0, "%s: balão em %.1f, desenho começa em %.1f" % [id, on_room.y, top])
		else:  # posto à mão, ao lado do móvel, para os botões da tela não o cobrirem
			check(anchor.is_equal_approx(Vector2(float(fixed[0]), float(fixed[1]))), "%s: balão em %s, a sala pede %s" % [id, anchor, fixed])
		var drawn: Vector2 = indicator.get_global_transform_with_canvas() * anchor
		check(drawn.distance_to(view.call("world_to_screen", on_room)) < 2.0, "%s: balão desenhado fora do lugar" % id)
	# O "?" da receita nova é uma bolinha, não um ovo (a altura da linha do texto não pode esticá-lo).
	check(state.recipe_can_sniff(), "com a Casa completa há receita para descobrir")
	var mark := _sprite("stove").get_node_or_null("RecipeSniff") as Control
	check(mark != null and is_equal_approx(mark.size.x, mark.size.y) and is_equal_approx(mark.size.x, 26.0), "bolinha do ? redonda (%s)" % [mark.size if mark != null else Vector2.ZERO])


## 8. Caminhos lisos sempre no chão, e 30 s andando sem um quadro fora dele.
func _paths() -> void:
	var walkable: Array = view.get("_walkable")
	var nav: AStarGrid2D = view.get("_nav")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var mover: RefCounted = load("res://scripts/world/walk_mover.gd").new()
	var time := 0.0
	var bad := 0
	for i in 60:
		var from := nav.get_point_position(walkable[rng.randi_range(0, walkable.size() - 1)])
		var to := nav.get_point_position(walkable[rng.randi_range(0, walkable.size() - 1)])
		var path: PackedVector2Array = view.call("walk_path", from, to)
		for k in range(1, path.size()):
			if not _on_floor(path[k - 1], path[k]):
				bad += 1
		if time < 30.0 and path.size() > 1:
			mover.call("start", path, 70.0, float(view.call("floor_squash")))
			var last := from
			while mover.call("active") and time < 30.0:
				mover.call("advance", 1.0 / 60.0)
				time += 1.0 / 60.0
				var now: Vector2 = mover.get("position")
				if not view.call("segment_free", now, now) or not _on_floor(last, now):
					bad += 1
				last = now
	check(bad == 0, "%d trechos fora do chão" % bad)
	check(time >= 30.0, "simulou só %.1f s" % time)


## Trecho no chão; raspar menos de meio pixel na quina de uma célula não conta.
func _on_floor(a: Vector2, b: Vector2) -> bool:
	for off: Vector2 in [Vector2.ZERO, Vector2(0.5, 0), Vector2(-0.5, 0), Vector2(0, 0.5), Vector2(0, -0.5)]:
		if view.call("segment_free", a + off, b + off):
			return true
	return false
