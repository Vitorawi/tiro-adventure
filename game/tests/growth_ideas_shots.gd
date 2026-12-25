extends SceneTree
## Esboços da tela do crescer para o Vitor escolher. NÃO é teste da suíte e nada do jogo usa isto.
##   godot --path game --resolution 390x844 -s res://tests/growth_ideas_shots.gd -- [--fase=puppy] [--ideia=lugares|cartoes|perto]
## PNGs em build/screenshots/ideias/<ideia>_<fase>.png

const UI := "res://assets/sprites/ui/"
const M := UI + "missions/"
const GOLD := Color("ffd23f")
const INK := Color("5b3413")
const SOFT := Color("8a6238")
## Onde se faz cada pedido: nome, cor da etiqueta, cenário e o pedaço dele que aparece (0 a 1).
const PLACES := {
	"cozinha": {"name": "Na cozinha", "color": "e07a1f", "tint": "fff0d9", "art": UI + "cook_together/v3/kitchen.png", "crop": [0.0, 0.06, 1.0, 0.34]},
	"praca": {"name": "Na Praça", "color": "2a9d8f", "tint": "e0f5f0", "art": UI + "trick/play/field_aula.webp", "crop": [0.0, 0.10, 1.0, 0.30]},
	"quintal": {"name": "No quintal", "color": "4f9a2a", "tint": "eaf6d8", "art": UI + "yard/ball/field.webp", "crop": [0.0, 0.24, 1.0, 0.44]},
	"palco": {"name": "Nos truques", "color": "c8433a", "tint": "ffe5df", "art": UI + "trick/play/field_show.webp", "crop": [0.1, 0.27, 0.9, 0.55]},
	"dia": {"name": "Dia e noite", "color": "4b55b8", "tint": "e6e8fb", "art": UI + "day/day.webp", "crop": [0.0, 0.18, 1.0, 0.62]},
	"casa": {"name": "Em casa", "color": "a8653a", "tint": "fbeadb", "art": UI + "home/home_room.png", "crop": [0.0, 0.10, 1.0, 0.42]},
	"presente": {"name": "Presente", "color": "c04f8a", "tint": "fde6f0", "art": UI + "missions/room_soft.png", "crop": [0.0, 0.45, 1.0, 0.8]},
}
const WHERE := {"feed": "cozinha", "home_mash": "cozinha", "dishes": "cozinha", "star_dish": "cozinha", "invented": "cozinha", "key_egg": "cozinha",
	"key_fruit": "cozinha", "key_fish": "cozinha", "meals": "cozinha", "milk_meal": "cozinha", "fish_meal": "cozinha", "play": "quintal", "catch": "quintal",
	"run": "quintal", "care_smart": "quintal", "tricks": "palco", "sit_good": "palco", "days": "dia", "courage": "praca", "walks": "praca", "routes": "praca",
	"friends": "praca", "leash": "presente", "key": "presente", "bow": "presente", "bath": "casa", "bed": "casa", "pillars": "casa", "care_coat": "casa"}
const ORDER := ["cozinha", "praca", "quintal", "palco", "dia", "casa", "presente"]
## Uma frase curtinha por pedido, para já se saber o que é sem tocar.
const SAY := {"dishes": "Que nunca comeu", "star_dish": "Feito no Cozinhar junto", "invented": "Um prato só seu", "key_egg": "Qualquer um que leve ovo",
	"key_fruit": "Qualquer um que leve fruta", "key_fish": "Qualquer um que leve peixe", "play": "Bolinha ou quintal", "catch": "Uma partida",
	"tricks": "Na Aula do Tiro", "sit_good": "Treinar mais", "days": "Dia e noite", "key": "Vem da banca da vovó"}
## Detalhe de duas palavras na etiqueta (ideia dos lugares).
const LITTLE := {"invented": "Invente um", "key_egg": "Dê a ele", "key_fruit": "Dê a ele", "key_fish": "Dê a ele", "star_dish": "Cozinhe junto", "catch": "Jogue uma vez", "key": "Vem da banca"}
const NAMES := {"dishes": "Pratos novos", "star_dish": "2 estrelas", "invented": "Inventado", "key_egg": "Com ovo", "key_fruit": "Com fruta", "key_fish": "Com peixe",
	"play": "Brincar", "catch": "Petiscos", "tricks": "Truques", "sit_good": "Senta bem", "days": "Patinhas", "key": "Argolinha"}

var state: Node
var phase := "puppy"
var ideas: Array[String] = ["lugares", "tocado", "cartoes"]
var pick := "key_fruit"
var done: Array = ["star_dish", "key_egg", "catch"]
var amounts := {"days": 3, "dishes": 5, "play": 5, "tricks": 1, "sit_good": 1, "courage": 34, "walks": 2, "routes": 1, "friends": 1}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--fase="): phase = arg.trim_prefix("--fase=")
		if arg.begins_with("--ideia="): ideas = [arg.trim_prefix("--ideia=")]
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../build/screenshots/ideias/"))
	state = root.get_node("GameState")
	state.call("reset")
	state.call("dev_set_phase", phase)
	state.get("progress").seen["intro"] = true
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer: child.queue_free()
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.2).timeout
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer: (node as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	for tab: Node in main.find_children("*Tab*", "Button", true, false): (tab as Button).visible = true
	var info: Dictionary = state.call("growth_info")
	var ui: GDScript = load("res://scripts/ui/growth_ui.gd")
	var steps: Array[Dictionary] = []
	for req: Dictionary in info.requirements:
		var view: Dictionary = ui.call("step_view", req)
		var id := str(req.id)
		var need := int(view.need)
		steps.append({"id": id, "title": str(view.title), "name": str(NAMES.get(id, view.short)), "say": str(SAY.get(id, view.hint)), "need": need,
			"have": need if done.has(id) else int(amounts.get(id, 0)), "done": done.has(id), "icon": ui.call("step_art", req), "place": WHERE.get(id, "casa"),
			"how": str(ui.call("how", req, view)).split(" Tipos")[0], "short_say": str(LITTLE.get(id, "Falta fazer")), "action": str(view.get("action_short", view.action))})
	for idea: String in ideas:
		var sketch := Sketch.new()
		sketch.idea = idea
		sketch.steps = steps
		sketch.phase = phase
		sketch.next_name = str(info.next.name)
		sketch.next_id = str(info.next.id)
		sketch.pick = pick if idea in ["tocado", "limpo_tocado"] else ""
		load("res://scripts/ui/frame_panel.gd").call("open", {"name": "GrowthScreen", "page": sketch})
		await create_timer(1.6).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../build/screenshots/ideias/%s_%s.png" % [idea, phase]))
		load("res://scripts/ui/frame_panel.gd").call("close_current")
		await create_timer(0.6).timeout
	quit()


class Sketch:
	extends Control
	var idea := ""
	var phase := ""
	var next_id := ""
	var next_name := ""
	var steps: Array[Dictionary] = []
	var pick := ""
	var bottom := 0.0
	var built := false
	var spots := {}
	var _home: GDScript
	var _text: GDScript
	var _page: GDScript

	func _pic(host: Control, texture: Texture2D, rect: Rect2, cover: bool = false) -> TextureRect:
		var picture := TextureRect.new()
		picture.texture = texture
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if texture.get_width() > 40 else CanvasItem.TEXTURE_FILTER_NEAREST
		picture.position = rect.position
		picture.size = rect.size
		host.add_child(picture)
		return picture

	func _panel(host: Control, rect: Rect2, color: Color, radius: int, border: Color = Color.TRANSPARENT, edge: int = 0, shade: int = 0) -> Panel:
		var panel := Panel.new()
		var look := StyleBoxFlat.new()
		look.bg_color = color
		look.set_corner_radius_all(radius)
		look.border_color = border
		look.set_border_width_all(edge)
		look.anti_aliasing_size = 0.8
		if shade > 0:
			look.shadow_color = Color(0.36, 0.2, 0.07, 0.28)
			look.shadow_size = shade
			look.shadow_offset = Vector2(0, shade * 0.6)
		panel.add_theme_stylebox_override("panel", look)
		panel.position = rect.position
		panel.size = rect.size
		host.add_child(panel)
		return panel

	func _say(host: Control, words: String, rect: Rect2, px: int, color: Color = INK, align: int = HORIZONTAL_ALIGNMENT_LEFT, edge: Color = Color.TRANSPARENT, edge_px: int = 0) -> Label:
		var label: Label = _home.call("text", host, words, rect, px, color, edge, edge_px)
		label.horizontal_alignment = align as HorizontalAlignment
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return label

	func _w(words: String, px: int) -> float:
		return float(_text.call("width_of", words, px))

	func place(area: Vector2, end_y: float) -> void:
		size = area
		bottom = end_y
		if not built:
			built = true
			build()

	func build() -> void:
		_home = load("res://scripts/ui/home_ui.gd")
		_text = load("res://scripts/ui/home_text.gd")
		_page = load("res://scripts/ui/growth_page.gd")
		if idea == "cartoes": _cards()
		elif idea.begins_with("limpo"): _clean()
		else: _places()
		if pick != "": _balloon()

	## Tocou: o balão sobe da própria coisa, com a frase e um botão só. O resto da tela continua à vista.
	func _balloon() -> void:
		var step: Dictionary = steps.filter(func(one: Dictionary) -> bool: return one.id == pick)[0]
		var at: Vector2 = spots[pick]
		var wide_box := 268.0
		var tall := 104.0
		var left := clampf(at.x - wide_box / 2.0, 10.0, size.x - wide_box - 10.0)
		var box := Rect2(left, at.y - tall - 12.0, wide_box, tall)
		_panel(self, box, Color("fffdf6"), 20, Color("f2b91f"), 3, 10)
		var tail := Polygon2D.new()
		tail.polygon = PackedVector2Array([Vector2(at.x - 11, box.end.y - 4), Vector2(at.x + 11, box.end.y - 4), Vector2(at.x, box.end.y + 10)])
		tail.color = Color("fffdf6")
		add_child(tail)
		var edge := Line2D.new()
		edge.points = PackedVector2Array([Vector2(at.x - 12, box.end.y - 3), Vector2(at.x, box.end.y + 11), Vector2(at.x + 12, box.end.y - 3)])
		edge.width = 3.0
		edge.default_color = Color("f2b91f")
		edge.antialiased = true
		add_child(edge)
		_say(self, step.title, Rect2(box.position + Vector2(16, 8), Vector2(wide_box - 32, 22)), 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
		_say(self, step.how, Rect2(box.position + Vector2(10, 30), Vector2(wide_box - 20, 18)), 14, SOFT, HORIZONTAL_ALIGNMENT_CENTER)
		_page.call("go_button", self, Rect2(box.position + Vector2(wide_box / 2.0 - 66.0, 53.0), Vector2(132, 42)), "Cozinhar", false, 20)

	func _missing() -> int:
		return steps.filter(func(step: Dictionary) -> bool: return not step.done).size()

	func _groups() -> Dictionary:
		var out := {}
		for place: String in ORDER:
			var inside: Array = steps.filter(func(step: Dictionary) -> bool: return step.place == place)
			if not inside.is_empty(): out[place] = inside
		return out

	func _dog(host: Control, at: Vector2, k: float) -> void:
		var figure: Node2D = _page.call("figure", phase)
		host.add_child(figure)
		figure.position = at
		figure.scale = Vector2.ONE * k

	func _check(host: Control, at: Vector2, px: float) -> void:
		_pic(host, load(UI + "home/step_done.png"), Rect2(at - Vector2(px, px) / 2.0, Vector2(px, px)))

	## O alto das duas ideias: ele hoje, ele crescido e quantos faltam. Sem placa.
	func _hero(tall: float) -> void:
		var clip := Control.new()
		clip.clip_contents = true
		clip.size = Vector2(size.x, tall + 30.0)
		add_child(clip)
		var ground := tall - 16.0
		var field := size.x * 2560.0 / 1152.0
		_pic(clip, load(UI + "yard/ball/field.webp"), Rect2(0, ground - 14.0 - field * 0.345, size.x, field))
		var k := clampf(tall / 200.0, 0.8, 1.0)
		var next_at := Vector2(size.x - 72.0, ground + 4.0)
		_panel(clip, Rect2(next_at + Vector2(-44, -9), Vector2(88, 15)), Color(0.1, 0.25, 0.02, 0.22), 8)
		_pic(clip, load(UI + "growth/next_%s.png" % ("young" if next_id in ["teething", "explorer"] else "adult")), Rect2(next_at + Vector2(-54.0, -152.0) * k, Vector2(108.0, 152.0) * k))
		var today := Vector2(62.0, ground)
		_panel(clip, Rect2(today + Vector2(-30, -7), Vector2(60, 12)), Color(0.1, 0.25, 0.02, 0.22), 6)
		_dog(clip, today, 1.3)
		var middle := size.x / 2.0 - 6.0
		var card := _panel(clip, Rect2(middle - 80.0, ground - 116.0 * k, 156.0, 74.0), Color(1.0, 0.985, 0.94, 0.97), 22, Color("ffffff"), 0, 5)
		_say(card, "Faltam %d" % _missing(), Rect2(0, 5, 156, 32), 26, INK, HORIZONTAL_ALIGNMENT_CENTER)
		_say(card, "para virar " + next_name, Rect2(0, 34, 156, 18), 14, Color("c26a10"), HORIZONTAL_ALIGNMENT_CENTER)
		_say(card, "na ordem que quiser", Rect2(0, 51, 156, 16), 12, SOFT, HORIZONTAL_ALIGNMENT_CENTER)

	func _count(host: Control, step: Dictionary, right: float, y: float, px: int = 14) -> void:
		var words := "%d/%d" % [step.have, step.need]
		var w := _w(words, px) + 14.0
		_panel(host, Rect2(right - w, y, w, 22.0), Color("f3dfbd"), 11)
		_say(host, words, Rect2(right - w, y, w, 21.0), px, INK, HORIZONTAL_ALIGNMENT_CENTER)

	func _bar(host: Control, rect: Rect2, part: float) -> void:
		_panel(host, rect, Color("ead2a8"), int(rect.size.y / 2.0))
		if part > 0.0: _panel(host, Rect2(rect.position, Vector2(maxf(rect.size.y, rect.size.x * part), rect.size.y)), Color("6fbf2f"), int(rect.size.y / 2.0))

	# --- Ideia 1: os lugares ---------------------------------------------------------------------------------------

	func _places() -> void:
		_panel(self, Rect2(Vector2.ZERO, size), Color("f6e2bf"), 0)
		var groups := _groups()
		var margin := 10.0
		var gap := 13.0
		var end := bottom - 10.0
		var rows: Array = _rows(groups)
		var units := 0.0
		for row: Array in rows: units += _lines(row, groups)
		var top := clampf(bottom * 0.262, 168.0, 200.0)
		_hero(top)
		var first := top + 14.0
		var cell_h := (end - first - gap * (rows.size() - 1) - rows.size() * 25.0) / units
		cell_h = minf(cell_h, 100.0)
		var y := first
		for row: Array in rows:
			var tall := _lines(row, groups) * cell_h + 25.0
			var share := 0.0
			for place: String in row: share += _span(groups[place].size())
			var x := margin
			var room := size.x - margin * 2.0 - 9.0 * (row.size() - 1)
			for place: String in row:
				var w: float = room * _span(groups[place].size()) / share
				_place(place, groups[place], Rect2(x, y, w, tall), cell_h)
				x += w + 9.0
			y += tall + gap

	func _span(count: int) -> float:
		return 1.25 if count == 1 else 2.0 if count == 2 else 3.0

	func _lines(row: Array, groups: Dictionary) -> int:
		var most := 1
		for place: String in row: most = maxi(most, 2 if groups[place].size() > 4 else 1)
		return most

	func _rows(groups: Dictionary) -> Array:
		var rows: Array = []
		var small: Array = []
		for place: String in groups:
			if groups[place].size() >= 3: rows.append([place])
			else: small.append(place)
		while not small.is_empty():
			rows.append(small.slice(0, 2))
			small = small.slice(2)
		return rows

	func _place(place: String, inside: Array, rect: Rect2, cell_h: float) -> void:
		var look: Dictionary = PLACES[place]
		var tone := Color(str(look.color))
		_panel(self, rect.grow(4.0), Color("fffaf0"), 22, Color("fffaf0"), 0, 5)
		var mask := _panel(self, rect, Color.WHITE, 18)
		mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		_scene(mask, look.art, look.crop, Rect2(Vector2.ZERO, rect.size))
		if place == "dia":
			var night := Control.new()
			night.clip_contents = true
			night.position.x = rect.size.x / 2.0
			night.size = Vector2(rect.size.x / 2.0, rect.size.y)
			mask.add_child(night)
			_scene(night, UI + "day/night.webp", look.crop, Rect2(Vector2(-rect.size.x / 2.0, 0), rect.size))
		_panel(mask, Rect2(Vector2.ZERO, rect.size), Color(1.0, 0.95, 0.84, 0.22), 0)
		var across := 3 if inside.size() > 4 else inside.size()
		var pad := 5.0
		var cell := Vector2((rect.size.x - pad * 2.0 - 5.0 * (across - 1)) / across, cell_h - 4.0)
		var lines := ceili(float(inside.size()) / across)
		if place == "cozinha":
			for line in lines: # prateleiras (na versão final, desenhadas junto com a cozinha)
				var y := 21.0 + line * (cell.y + 5.0) + cell.y - 39.0
				_panel(mask, Rect2(-10, y, rect.size.x + 20, 9), Color("a35a24"), 3, Color("7c3f14"), 0, 5)
				_panel(mask, Rect2(-10, y, rect.size.x + 20, 3), Color("d98a45"), 2)
		for i in inside.size():
			var at := rect.position + Vector2(pad + (i % across) * (cell.x + 5.0), 21.0 + float(i / across) * (cell.y + 5.0))
			_thing(inside[i], Rect2(at, cell))
		var tag_w := _w(str(look.name), 15) + 22.0
		_panel(self, Rect2(rect.position + Vector2(10, -12), Vector2(tag_w, 27)), tone, 14, Color("fffaf0"), 2)
		_say(self, look.name, Rect2(rect.position + Vector2(10, -12), Vector2(tag_w, 26)), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)

	func _scene(host: Control, path: String, crop: Array, rect: Rect2) -> void:
		var atlas := AtlasTexture.new()
		atlas.atlas = load(path)
		var full: Vector2 = atlas.atlas.get_size()
		atlas.region = Rect2(full.x * float(crop[0]), full.y * float(crop[1]), full.x * (float(crop[2]) - float(crop[0])), full.y * (float(crop[3]) - float(crop[1])))
		_pic(host, atlas, rect, true)

	## Um pedido: a coisa em pé no lugar dela e, embaixo, a etiqueta com o nome e quanto falta.
	func _thing(step: Dictionary, rect: Rect2) -> void:
		var icon := minf(rect.size.y - 37.0, 60.0)
		var feet := rect.position + Vector2(rect.size.x / 2.0, rect.size.y - 37.0)
		spots[step.id] = feet + Vector2(0, -icon)
		if step.done: # feito: brilha
			var rays := _pic(self, load(M + "rays.png"), Rect2(feet + Vector2(-icon * 0.85, -icon * 1.35), Vector2(icon, icon) * 1.7))
			rays.modulate = Color(1.0, 0.86, 0.3, 1.0)
		_panel(self, Rect2(feet + Vector2(-icon * 0.36, -4), Vector2(icon * 0.72, 8)), Color(0.15, 0.06, 0.0, 0.3), 4)
		_pic(self, step.icon, Rect2(feet + Vector2(-icon / 2.0, -icon), Vector2(icon, icon)))
		if step.done: _check(self, feet + Vector2(icon * 0.5, -icon + 10.0), 25.0)
		var tag := _panel(self, Rect2(rect.position.x, rect.end.y - 36.0, rect.size.x, 35.0), Color("ffe58f") if step.done else Color("fffaf0"), 12, Color.TRANSPARENT, 0, 3)
		var words: String = step.title if _w(step.title, 14) < rect.size.x - 10.0 else step.name
		_say(tag, words, Rect2(0, 1, rect.size.x, 18), 14, INK, HORIZONTAL_ALIGNMENT_CENTER)
		if step.done: _say(tag, "Feito!", Rect2(0, 17, rect.size.x, 16), 13, Color("4d8a12"), HORIZONTAL_ALIGNMENT_CENTER)
		elif int(step.need) > 1:
			var count := "%d de %d" % [step.have, step.need]
			var cw := _w(count, 13)
			var bw := minf(rect.size.x - cw - 24.0, 60.0)
			var x := (rect.size.x - bw - cw - 6.0) / 2.0
			_bar(tag, Rect2(x, 22.0, bw, 7.0), float(step.have) / float(step.need))
			_say(tag, count, Rect2(x + bw + 6.0, 17, cw + 4.0, 16), 13, Color("c26a10"))
		else: _say(tag, step.short_say, Rect2(0, 17, rect.size.x, 16), 12, SOFT, HORIZONTAL_ALIGNMENT_CENTER)

	# --- Ideia 2: um cartão por pedido, com a frase --------------------------------------------------------------

	func _cards() -> void:
		_panel(self, Rect2(Vector2.ZERO, size), Color("fbeed3"), 0)
		var groups := _groups()
		var end := bottom - 6.0
		var top := clampf(bottom * 0.235, 150.0, 178.0)
		_hero(top)
		_panel(self, Rect2(0, top, size.x, size.y), Color("fbeed3"), 24, Color.TRANSPARENT, 0, 6)
		var rows: Array = _card_rows(groups)
		var heads := rows.filter(func(row: Dictionary) -> bool: return row.has("heads")).size()
		var lines := rows.size() - heads
		var tall := minf((end - top - 8.0 - heads * 24.0) / lines, 66.0)
		var y := top + 8.0
		var half := (size.x - 20.0 - 8.0) / 2.0
		for row: Dictionary in rows:
			if row.has("heads"):
				for i in row.heads.size():
					var look: Dictionary = PLACES[row.heads[i]]
					_panel(self, Rect2(12.0 + i * (half + 8.0), y + 5.0, 12, 12), Color(str(look.color)), 6)
					_say(self, look.name, Rect2(30.0 + i * (half + 8.0), y + 1.0, half, 20), 15, Color(str(look.color)))
				y += 24.0
				continue
			for i in row.steps.size(): _card(row.steps[i], Rect2(10.0 + i * (half + 8.0), y, half, tall - 6.0))
			y += tall

	func _card_rows(groups: Dictionary) -> Array:
		var rows: Array = []
		var lone: Array = []
		for place: String in groups:
			if groups[place].size() == 1:
				lone.append(place)
				continue
			rows.append({"heads": [place]})
			for i in range(0, groups[place].size(), 2): rows.append({"steps": groups[place].slice(i, i + 2)})
		for i in range(0, lone.size(), 2):
			var pair := lone.slice(i, i + 2)
			rows.append({"heads": pair})
			rows.append({"steps": pair.map(func(place: String) -> Dictionary: return groups[place][0])})
		return rows

	func _card(step: Dictionary, rect: Rect2) -> void:
		var look: Dictionary = PLACES[step.place]
		var tone := Color(str(look.color))
		var tile := _panel(self, rect, Color("ffe9a6") if step.done else Color("fffdf8"), 15, Color("f2b91f") if step.done else tone.lerp(Color.WHITE, 0.55), 2, 2)
		var icon := minf(rect.size.y - 14.0, 44.0)
		_pic(tile, step.icon, Rect2(6.0, (rect.size.y - icon) / 2.0, icon, icon))
		var x := icon + 11.0
		var w := rect.size.x - x - 6.0
		var words: String = step.title if _w(step.title, 14) <= w else step.name
		_say(tile, words, Rect2(x, 5.0, w, 18), 14)
		if step.done:
			_check(tile, Vector2(rect.size.x - 15.0, rect.size.y - 15.0), 24.0)
			_say(tile, "Feito!", Rect2(x, 24.0, w, 17), 13, Color("4d8a12"))
			return
		var label: Label = _say(tile, "", Rect2(x, 22.0, w, 30), 12, SOFT)
		var sizes: Array[int] = [12]
		_text.call("fit", label, step.say, w, sizes, 2 if int(step.need) == 1 else 1)
		label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		if int(step.need) > 1:
			var count := "%d/%d" % [step.have, step.need]
			var cw := _w(count, 13)
			_bar(tile, Rect2(x, rect.size.y - 14.0, w - cw - 8.0, 7.0), float(step.have) / float(step.need))
			_say(tile, count, Rect2(rect.size.x - cw - 8.0, rect.size.y - 20.0, cw + 4.0, 18), 13, Color("c26a10"))

	# --- Ideia 1 limpa: cor lisa por lugar, a coisa grande e o nome. Sem foto de fundo, sem etiqueta, sem barrinha ---

	const CALM := {"cozinha": ["ffe9cd", "b5651d", "e9b67a"], "praca": ["d9f1ec", "1f8578", "a9dccf"], "quintal": ["e4f3cb", "4a8a22", "bfe08d"],
		"palco": ["fde0d8", "b8443a", "f3b8a8"], "dia": ["fff0b8", "a07008", "ffe08a"], "casa": ["f3e4d4", "91592f", "dfc3a4"], "presente": ["fbe0ec", "b0447c", "f2bcd4"]}
	const PLAIN := {"star_dish": "2 estrelas", "invented": "Inventar um", "key_egg": "Com ovo", "key_fruit": "Com fruta", "key_fish": "Com peixe", "catch": "Petiscos", "play": "Brincar",
		"sit_good": "Senta", "tricks": "Truques", "days": "Patinhas", "key": "Argolinha", "dishes": "Pratos novos"}

	func _ellipse(host: Control, center: Vector2, radius: Vector2, color: Color) -> void:
		var points := PackedVector2Array()
		for i in 64: points.append(center + Vector2(cos(TAU * i / 64.0), sin(TAU * i / 64.0)) * radius)
		var shape := Polygon2D.new()
		shape.polygon = points
		shape.color = color
		host.add_child(shape)

	func _clean() -> void:
		_panel(self, Rect2(Vector2.ZERO, size), Color("fffaf0"), 0)
		var groups := _groups()
		var rows: Array = _rows(groups)
		var units := 0.0
		for row: Array in rows: units += _lines(row, groups)
		var end := bottom - 14.0
		var top := clampf(bottom * 0.27, 172.0, 206.0)
		var gap := 12.0
		var first := top + 14.0
		var cell_h := minf((end - first - gap * (rows.size() - 1) - rows.size() * 30.0) / units, 104.0)
		_clean_hero(top)
		var y := first
		for row: Array in rows:
			var tall := _lines(row, groups) * cell_h + 30.0
			var share := 0.0
			for place: String in row: share += _span(groups[place].size())
			var x := 14.0
			var room := size.x - 28.0 - gap * (row.size() - 1)
			for place: String in row:
				var w: float = room * _span(groups[place].size()) / share
				_calm(place, groups[place], Rect2(x, y, w, tall), cell_h)
				x += w + gap
			y += tall + gap

	func _clean_hero(tall: float) -> void:
		var clip := _panel(self, Rect2(0, 0, size.x, tall), Color("d8f0f5"), 0)
		clip.clip_contents = true
		_ellipse(clip, Vector2(size.x * 0.5, tall + 62.0), Vector2(size.x * 0.78, 108.0), Color("b9de83"))
		var k := clampf(tall / 200.0, 0.82, 1.0)
		var ground := tall - 20.0
		_ellipse(clip, Vector2(size.x - 72.0, ground + 2.0), Vector2(42, 7), Color(0.2, 0.4, 0.05, 0.25))
		_pic(clip, load(UI + "growth/next_%s.png" % ("young" if next_id in ["teething", "explorer"] else "adult")), Rect2(Vector2(size.x - 72.0, ground + 4.0) + Vector2(-54.0, -152.0) * k, Vector2(108.0, 152.0) * k))
		_ellipse(clip, Vector2(62.0, ground), Vector2(28, 5), Color(0.2, 0.4, 0.05, 0.25))
		_dog(clip, Vector2(62.0, ground), 1.3)
		var middle := size.x / 2.0 - 6.0
		_say(clip, "Faltam %d" % _missing(), Rect2(middle - 90, ground - 112.0 * k, 180, 40), 34, INK, HORIZONTAL_ALIGNMENT_CENTER)
		_say(clip, "para virar " + next_name, Rect2(middle - 90, ground - 110.0 * k + 37.0, 180, 20), 15 if next_name.length() < 10 else 14, Color("b85f0c"), HORIZONTAL_ALIGNMENT_CENTER)

	func _calm(place: String, inside: Array, rect: Rect2, cell_h: float) -> void:
		var look: Array = CALM[place]
		var card := _panel(self, rect, Color(str(look[0])), 22)
		var across := 3 if inside.size() > 4 else inside.size()
		var cell := Vector2((rect.size.x - 12.0) / across, cell_h)
		_say(card, PLACES[place].name, Rect2(14, 5, rect.size.x - 20, 22), 16, Color(str(look[1])))
		for i in inside.size():
			_calm_thing(card, inside[i], Rect2(Vector2(6.0 + (i % across) * cell.x, 26.0 + float(i / across) * cell.y), cell), Color(str(look[2])))

	func _calm_thing(card: Control, step: Dictionary, rect: Rect2, floor_tone: Color) -> void:
		var counted: bool = int(step.need) > 1 and not step.done
		var icon := minf(rect.size.y - 42.0, 66.0)
		var feet := rect.position + Vector2(rect.size.x / 2.0, 2.0 + icon)
		spots[step.id] = card.position + feet + Vector2(0, -icon)
		_ellipse(card, feet + Vector2(0, -2), Vector2(icon * 0.52, 6), floor_tone)
		var picture := _pic(card, step.icon, Rect2(feet + Vector2(-icon / 2.0, -icon), Vector2(icon, icon)))
		if step.done:
			picture.modulate = Color(1, 1, 1, 0.45)
			_check(card, feet + Vector2(icon * 0.34, -12.0), 26.0)
		_say(card, str(PLAIN.get(step.id, step.name)), Rect2(rect.position.x, feet.y + 4.0, rect.size.x, 18), 15, Color(INK, 0.55) if step.done else INK, HORIZONTAL_ALIGNMENT_CENTER)
		if counted: _say(card, "%d de %d" % [step.have, step.need], Rect2(rect.position.x, feet.y + 20.0, rect.size.x, 17), 14, Color("c26a10"), HORIZONTAL_ALIGNMENT_CENTER)
