extends RefCounted
## Monta o quadro da tela de Missões só com as peças (quarto suave, pessoa, balão, rostos e trilha), com os dados
## das fotos-alvo do protótipo. Usado pela vitrine (`mission_parts_shots`) e pelo `mission_parts_test`. Carregue com
## `load` depois dos autoloads.

const NAMES := ["01_cenouras", "02_banho", "03_dar", "04_hoje", "05_passos_setas", "06_conta_grande", "07_fala",
	"08_tres_passos", "09_pronta_uma", "10_prontas_tres", "13_novidade", "14_comeco", "15_feito"]


static func _person(who: String, level: float, icon: Texture2D, ready := false, count := 1, clock := 0) -> Dictionary:
	return {"npc": who, "level": level, "icon": icon, "ready": ready, "count": count, "clock": clock}


static func _step(icon: Texture2D, have := 0, need := 1) -> Dictionary:
	return {"icon": icon, "have": have, "need": need, "done": have >= need}


static func _card(who: String, text: String, extra: Dictionary = {}) -> Dictionary:
	var result := {"key": who + ":" + text, "name": str(QuestArt.look(who).tag), "index": 1, "total": 1, "text": text,
		"chat": false, "slots": [], "now": 0, "icon": null, "have": 0, "need": 0, "prizes": [], "gold": false,
		"btn": "go", "btn_text": "Ir", "clock": 0}
	result.merge(extra, true)
	return result


static func _paid(coins: int, bones := 0) -> Array[Dictionary]:
	return QuestArt.prizes({"coins": coins}, bones)


static func _art(path: String) -> Texture2D:
	return load(QuestArt.DIR + path + ".png")


## {road, faces, selected, mid, content, win}
static func scene(id: String) -> Dictionary:
	var carrot := QuestArt.item("carrot")
	var bath := QuestArt.icon("action_bathe")
	var ball := QuestArt.icon("action_play")
	var soup := QuestArt.item("vegetable_soup")
	var fish := QuestArt.item("fish_tilapia")
	var wheat := QuestArt.item("wheat")
	var cabbage := _art("home/farm_cabbage")
	var bolota := QuestArt.icon("friend_bolota")
	var sun := _art("home/home_nova_sun")
	var normal: Array[Dictionary] = [_person("bloblo", 0.25, carrot), _person("lais", 0.0, bath), _person("nina", 0.0, ball),
		_person("merchant", 1.0, soup, true), _person("tiro", 0.08, sun)]
	var full: Array[Dictionary] = [_person("bloblo", 0.0, wheat, false, 5), _person("nina", 0.28, bolota, false, 2),
		_person("lais", 0.0, bath), _person("merchant", 1.0, soup, true), _person("tiro", 0.08, sun)]
	var result := {"road": [2, 4, 6, false], "faces": normal, "selected": "bloblo", "mid": "bloblo", "win": false}
	match id:
		"01_cenouras":
			result.content = _card("bloblo", "Colher cenouras", {"icon": carrot, "have": 1, "need": 4, "prizes": _paid(15, 1)})
		"02_banho":
			result.selected = "lais"
			result.mid = "lais"
			result.content = _card("lais", "Dar banho no Tiro", {"icon": bath, "need": 1, "prizes": _paid(10)})
		"03_dar":
			result.selected = "merchant"
			result.mid = "merchant"
			result.content = _card("merchant", "Levar sopinhas", {"icon": soup, "have": 2, "need": 2, "prizes": _paid(45),
				"btn": "give", "btn_text": "Dar"})
		"04_hoje":
			result.selected = "tiro"
			result.mid = "tiro"
			result.content = _card("tiro", "Colher cenouras", {"slots": [_step(carrot, 1, 4), _step(fish), _step(soup)], "prizes": _paid(20)})
		"05_passos_setas":
			result.road = [16, 2, 8, false]
			result.faces = full
			result.content = _card("bloblo", "Colher trigo", {"index": 1, "total": 5, "prizes": _paid(15, 1),
				"slots": [_step(wheat), _step(QuestArt.item("milk"))]})
		"06_conta_grande":
			result.road = [16, 2, 8, false]
			result.faces = full.duplicate(true)
			result.faces[0] = _person("bloblo", 0.375, cabbage, false, 5)
			result.content = _card("bloblo", "Colher hortaliças", {"index": 2, "total": 5, "icon": cabbage, "have": 3, "need": 8, "prizes": _paid(5)})
		"07_fala", "08_tres_passos":
			result.road = [16, 2, 8, false]
			result.faces = full
			result.selected = "nina"
			result.mid = "nina"
			if id == "07_fala":
				result.content = _card("nina", "O Bolota é medroso igual ao Tiro e só aparece para quem já é Valente.",
					{"index": 1, "total": 2, "chat": true, "btn": ""})
			else:
				result.content = _card("nina", "Conhecer o Bolota", {"index": 1, "total": 2, "prizes": _paid(20),
					"slots": [_step(bolota), _step(QuestArt.item("dish_petisco_banana+leite_1")), _step(_art("courage/courage_medal_3"), 41, 48)]})
		"09_pronta_uma", "10_prontas_tres":
			var many := id == "10_prontas_tres"
			result.road = [11, 5, 6, false]
			result.win = true
			result.selected = "lais" if many else "bloblo"
			result.mid = result.selected
			result.faces = [_person("bloblo", 1.0, fish, true), _person("lais", 1.0 if many else 0.0, bath, many),
				_person("merchant", 1.0, soup, true)] as Array[Dictionary]
			result.content = _card(result.mid, "3 prontas!" if many else "Completou!", {"gold": true,
				"prizes": _paid(65 if many else 10, 1), "btn": "claim", "btn_text": "Pegar tudo" if many else "Pegar"})
		"13_novidade":
			result.road = [12, 0, 7, false]
			result.faces = [_person("lais", 0.0, bath), _person("merchant", 1.0, soup, true)] as Array[Dictionary]
			result.selected = ""
			result.mid = "news"
			result.content = _card("lais", "A Praça abriu!", {"name": "Novo!"})
		"14_comeco":
			result.road = [1, 2, 13, false]
			result.faces = [_person("lais", 0.0, bath)] as Array[Dictionary]
			result.selected = "lais"
			result.mid = "lais"
			result.content = _card("lais", "Dar banho no Tiro", {"icon": bath, "need": 1, "prizes": _paid(10, 1)})
		"15_feito":
			result.road = [12, 2, 7, false]
			result.faces = [] as Array[Dictionary]
			result.selected = ""
			result.mid = "tiro"
			result.content = _card("tiro", "Tudo feito por hoje!", {"name": "Tiro", "btn": "play", "btn_text": "Brincar"})
	return result


## O quadro inteiro, do tamanho da tela lógica. Devolve a raiz; as peças ficam nos metadados.
static func build(size: Vector2) -> Control:
	var root := Control.new()
	root.size = size
	var layout := MissionLayout.of(size)
	var x0: float = layout.x0
	for file: String in ["home/home_room", "missions/room_soft"]:
		var back := _image(root, _art(file))
		var native := back.texture.get_size()
		var shown := native * maxf(size.x / native.x, size.y / native.y)
		back.position = (size - shown) / 2.0
		back.size = shown
		back.stretch_mode = TextureRect.STRETCH_SCALE
	var rays := _image(root, _art("missions/rays"))
	rays.position = Vector2(x0 - 100.0, float(layout.ptop) - 400.0)
	rays.size = Vector2(560.0, 560.0)
	rays.modulate.a = 0.9
	var tiro := TextureRect.new()
	tiro.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tiro.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tiro.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tiro.size = Vector2(512.0, 432.0)
	tiro.position = Vector2(x0 + 180.0 - 256.0, float(layout.tiro_feet) - 369.5)
	root.add_child(tiro)
	var animator := PetAnimator.new()
	animator.allow_illustrated_puppy = true
	root.add_child(animator)
	animator.setup(tiro)
	var clip := Control.new()
	clip.clip_contents = true
	clip.position = (layout.person_box as Rect2).position
	clip.size = (layout.person_box as Rect2).size
	root.add_child(clip)
	var person := _image(clip, null)
	var balloon := MissionBalloon.new()
	balloon.position = layout.balloon
	root.add_child(balloon)
	var faces := MissionFaces.new()
	faces.position = Vector2(x0, layout.faces_y)
	root.add_child(faces)
	var road := MissionRoad.new()
	road.position = (layout.road as Rect2).position
	root.add_child(road)
	for pair: Array in [["layout", layout], ["rays", rays], ["tiro", tiro], ["person", person], ["balloon", balloon],
			["faces", faces], ["road", road]]:
		root.set_meta(pair[0], pair[1])
	return root


static func _image(host: Control, texture: Texture2D) -> TextureRect:
	var result := TextureRect.new()
	result.texture = texture
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(result)
	return result


static func show(root: Control, id: String) -> void:
	var data := scene(id)
	var layout: Dictionary = root.get_meta("layout")
	var x0: float = layout.x0
	var hp: float = layout.hp
	var mid: String = data.mid
	(root.get_meta("rays") as CanvasItem).visible = data.win
	(root.get_meta("tiro") as CanvasItem).visible = mid == "tiro"
	var person: TextureRect = root.get_meta("person")
	person.visible = mid != "tiro"
	if mid == "news":
		person.texture = _art("missions/open_praca")
		var width := 212.0 * person.texture.get_width() / person.texture.get_height()
		person.position = Vector2(68.0, MissionLayout.OVERHANG + hp - 228.0)
		person.size = Vector2(width, 212.0)
	elif mid != "tiro":
		person.texture = QuestArt.person(mid)
		var width := hp * person.texture.get_width() / person.texture.get_height()
		person.position = Vector2(x0 * 0.0 + 180.0 - width / 2.0 + float(QuestArt.look(mid).dx), MissionLayout.OVERHANG)
		person.size = Vector2(width, hp)
	var balloon: MissionBalloon = root.get_meta("balloon")
	balloon.set_content(data.content)
	var faces: MissionFaces = root.get_meta("faces")
	faces.set_people(data.faces)
	faces.select(data.selected)
	var road: MissionRoad = root.get_meta("road")
	road.set_road(data.road[0], data.road[1], data.road[2], data.road[3])
